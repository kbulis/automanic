#!/bin/sh
set -e -o pipefail

if [[ $# == 0 ]]; then
  echo "🌯 no command provided. exiting..."
  exit 1
fi

# A trailing now skips initializing, so drop it from the arguments before any
# position is read.
now=""
eval last=\"\${$#}\"
if [[ $# -gt 1 && "$last" == "now" ]]; then
  now="now"
  args=""
  i=1
  while [[ $i -lt $# ]]; do
    args="$args \"\${$i}\""
    i=$((i + 1))
  done
  eval set -- $args
fi

case $1 in
    "shell" | "nuke" | "plan" | "apply" | "publish" | "unpublish" | "destroy" | "outputs")
        ;;
    *)
        echo "🤦 invalid command. expecting one of:"
        echo "  shell [ path/to/configuration stage [ now ] ]"
        echo "  nuke path/to/configuration"
        echo "  ( plan | apply | destroy | outputs ) path/to/configuration stage [ now ]"
        echo "  publish path/to/configuration stage project application chart [ deploying [ commandargs ] ] [ now ]"
        echo "  unpublish path/to/configuration stage project application chart [ now ]"
        echo "a trailing now skips initializing."
        exit 1
        ;;
esac
echo "🗃️ configuration details"
echo
cat /opt/deploy/builton.txt
terraform --version
aws --version
aws sts get-caller-identity --query Arn --output text || {
  echo "💥 failed to identify aws caller (check credentials). exiting..."
  exit 1
}
# A bare shell opens straight away; one given a configuration and stage
# initializes it first and opens with its outputs loaded.
if [[ "$1" == "shell" && "$2" == "" ]]; then
  echo && echo "▶️ opening shell"
  /bin/sh
  exit 0
fi
if [[ "$2" == "" ]]; then
  echo "🌯 back end required. exiting..."
  exit 1
fi
if [[ "$1" == "nuke" ]]; then
  echo && echo "💣 nuking folder"
  rm -rf "$2/.terraform"
  rm -rf "$2/.kube"
  exit 0
fi
if [[ "$3" == "" || "$3" == "default" ]] || printf "$3" | grep -Ev "^[a-z]+$" > /dev/null; then
  echo "👎 invalid stage label '$3' (keep it simple and short). exiting..."
  exit 1
fi
if printf "$4" | grep -Ev "^[a-z]+$" > /dev/null; then
  echo "👎 invalid project '$4' (keep it simple). exiting..."
  exit 1
fi
if printf "$5" | grep -Ev "^[a-z]+$" > /dev/null; then
  echo "👎 invalid application '$5' (keep it simple). exiting..."
  exit 1
fi
if [[ "$now" == "" ]]; then
  echo && echo "🌮 initializing"
  terraform -chdir="$2" init -input=false -reconfigure
  echo && echo "🌮 listing available stages"
  terraform -chdir="$2" workspace list
  echo "🌮 selecting stage $3"
  terraform -chdir="$2" workspace select -or-create "$3"
else
  echo && echo "🌮 selecting stage $3"
  terraform -chdir="$2" workspace select -or-create "$3"
fi
case $1 in
    "plan")
        echo && echo "🤖 planning"
        terraform -chdir="$2" plan
        ;;
    "apply")
        echo && echo "🤖 applying"
        terraform -chdir="$2" apply -auto-approve
        echo && echo "🤖 outputs"
        terraform -chdir="$2" output -json | jq -r 'to_entries[] | if .value.sensitive then "# export \(.key | ascii_upcase)=<sensitive>" else "export \(.key | ascii_upcase)=\(.value.value | if type == "string" then . else tojson end | @sh)" end'
        ;;
    "publish")
        echo && echo "🚀 publishing"
        if [[ "$4" == "" || "$5" == "" || "$6" == "" ]]; then
          echo "👎 publish requires project, application and chart. exiting..."
          exit 1
        fi
        if [[ ! -f "$2/charts/services/values.yaml" ]]; then
          echo "👎 expecting $2/charts/services/values.yaml, but not found. exiting..."
          exit 1
        fi
        variables=$(aws ssm get-parameter --name "/$4/$5/$3/variables" --query Parameter.Value --output text --with-decryption)
        export $(echo "$variables" | xargs)
        exports=$(terraform -chdir="$2" output -json | jq -r 'to_entries[] | "export \(.key | ascii_upcase)=\(.value.value | if type == "string" then . else tojson end | @sh)"')
        eval "$exports"
        if [[ "$CLUSTER_NAME" == "" || "$NAMESPACE" == "" ]]; then
          echo "👎 expecting CLUSTER_NAME and NAMESPACE in /$4/$5/$3/variables, but not found. exiting..."
          exit 1
        fi
        export KUBECONFIG="/tmp/$4/$5/$3/kubeconfig.yaml"
        mkdir -p "/tmp/$4/$5/$3/"
        # The cluster may admit only a manager role, so assume it for the
        # kubeconfig alone when one is set, both to look the cluster up and
        # to sign in to it, keeping the caller's own credentials for
        # terraform state and ssm.
        aws eks update-kubeconfig --name "$CLUSTER_NAME" ${CLUSTER_MANAGER_ROLE_ARN:+--role-arn "$CLUSTER_MANAGER_ROLE_ARN" --assume-role-arn "$CLUSTER_MANAGER_ROLE_ARN"} --kubeconfig "/tmp/$4/$5/$3/kubeconfig.yaml" || {
          echo "💥 failed to set cluster config to ${CLUSTER_NAME}"
          exit 1
        }
        envsubst < "$2/charts/services/values.yaml" > "/tmp/$4/$5/$3/interpolated.yaml" || {
          echo "💥 failed to generate interpolated settings"
          exit 1
        }
        if [[ "$6" == "migrations" ]]; then
          kubectl delete job --namespace "$5-$NAMESPACE" --kubeconfig "/tmp/$4/$5/$3/kubeconfig.yaml" --ignore-not-found true migrations
        fi
        helm dependency update "$2/charts/$6" || {
          echo "💥 failed to refresh chart dependencies"
          exit 1
        }
        helm upgrade --install --atomic --timeout 15m --create-namespace --namespace "$5-$NAMESPACE" --kubeconfig "/tmp/$4/$5/$3/kubeconfig.yaml" --values "/tmp/$4/$5/$3/interpolated.yaml" --set-string global.deploying="$7" --set-string global.commandargs="$8" "$(echo "$6" | sed 's/[\/_]/-/g')" "$2/charts/$6" || {
          echo "💥 failed to upgrade $5-${NAMESPACE} $6"
          exit 1
        }
        rm -rf "/tmp/$4/$5/$3/"
        ;;
    "unpublish")
        echo && echo "🧹 unpublishing"
        if [[ "$4" == "" || "$5" == "" || "$6" == "" ]]; then
          echo "👎 unpublish requires project, application and chart. exiting..."
          exit 1
        fi
        exports=$(terraform -chdir="$2" output -json | jq -r 'to_entries[] | "export \(.key | ascii_upcase)=\(.value.value | if type == "string" then . else tojson end | @sh)"')
        eval "$exports"
        if [[ "$CLUSTER_NAME" == "" || "$NAMESPACE" == "" ]]; then
          echo "👎 expecting CLUSTER_NAME in the outputs and NAMESPACE in the environment, but not found. exiting..."
          exit 1
        fi
        export KUBECONFIG="/tmp/$4/$5/$3/kubeconfig.yaml"
        mkdir -p "/tmp/$4/$5/$3/"
        aws eks update-kubeconfig --name "$CLUSTER_NAME" ${CLUSTER_MANAGER_ROLE_ARN:+--role-arn "$CLUSTER_MANAGER_ROLE_ARN" --assume-role-arn "$CLUSTER_MANAGER_ROLE_ARN"} --kubeconfig "/tmp/$4/$5/$3/kubeconfig.yaml" || {
          echo "💥 failed to set cluster config to ${CLUSTER_NAME}"
          exit 1
        }
        helm uninstall --ignore-not-found --wait --timeout 15m --namespace "$5-$NAMESPACE" --kubeconfig "/tmp/$4/$5/$3/kubeconfig.yaml" "$(echo "$6" | sed 's/[\/_]/-/g')" || {
          echo "💥 failed to uninstall $5-${NAMESPACE} $6"
          exit 1
        }
        # Publish creates the namespace, so the last release out deletes it,
        # which waits until whatever kubernetes made in aws for it, like load
        # balancers and ebs volumes, is gone.
        if [[ "$(helm list --all --short --namespace "$5-$NAMESPACE" --kubeconfig "/tmp/$4/$5/$3/kubeconfig.yaml")" == "" ]]; then
          echo && echo "🗑️ dropping namespace $5-$NAMESPACE"
          kubectl delete namespace --ignore-not-found --wait --timeout 15m --kubeconfig "/tmp/$4/$5/$3/kubeconfig.yaml" "$5-$NAMESPACE" || {
            echo "💥 failed to delete namespace $5-${NAMESPACE}"
            exit 1
          }
        fi
        rm -rf "/tmp/$4/$5/$3/"
        ;;
    "destroy")
        echo && echo "🧨 destroying"
        terraform -chdir="$2" destroy -auto-approve
        echo && echo "🗑️ dropping"
        terraform -chdir="$2" workspace select default
        terraform -chdir="$2" workspace delete "$3"
        ;;
    "shell")
        echo && echo "🤖 loading outputs"
        exports=$(terraform -chdir="$2" output -json | jq -r 'to_entries[] | "export \(.key | ascii_upcase)=\(.value.value | if type == "string" then . else tojson end | @sh)"')
        eval "$exports"
        # With a cluster among the outputs, write the kubeconfig for it, as
        # the manager role when one is set, so kubectl and helm reach the
        # cluster as soon as the shell opens.
        if [[ "$CLUSTER_NAME" != "" ]]; then
          echo && echo "🤖 configuring cluster access"
          aws eks update-kubeconfig --name "$CLUSTER_NAME" ${CLUSTER_MANAGER_ROLE_ARN:+--role-arn "$CLUSTER_MANAGER_ROLE_ARN" --assume-role-arn "$CLUSTER_MANAGER_ROLE_ARN"} || {
            echo "💥 failed to set cluster config to ${CLUSTER_NAME}"
            exit 1
          }
        fi
        echo && echo "▶️ opening shell"
        exec /bin/sh
        ;;
    "outputs")
        echo && echo "🤖 outputs"
        terraform -chdir="$2" output -json | jq -r 'to_entries[] | "export \(.key | ascii_upcase)=\(.value.value | if type == "string" then . else tojson end | @sh)"' > "$2/outputs.vars"
        terraform -chdir="$2" output -json | jq -r 'to_entries[] | "\(.key | ascii_upcase)=\(.value.value | if type == "string" then . else tojson end)"' | tee "$2/outputs.env"
        ;;
esac
