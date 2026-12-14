# kubectl kmoot in use: check the cluster, scaffold a crew, create its Moot, install the crew into the
# Moot's namespace, ask it a question.
# Needs a cluster with the Kubemoot operator and a model catalog entry that can call
# tools, plus kubectl kmoot and helm on PATH. Render with `make recordings`.
Output static/recordings/kmoot.gif
Output static/recordings/kmoot.webm
Source tapes/settings.tape

Hide
Type "export PS1='READY> ' && cd $(mktemp -d) && clear"
Enter
Show

Type "kubectl kmoot status"
Enter
Wait+Screen@30s /Kubemoot/
Sleep 2s

Type "kubectl kmoot model list"
Enter
Sleep 3s

Type "kubectl kmoot create hello --chart --members 1 --no-input"
Enter
Sleep 3s

Type "kubectl kmoot moot create hello"
Enter
Wait+Screen@30s /moot\/hello created/
Sleep 1s

Type "kubectl wait --for=jsonpath='{.status.namespace}'=hello moot/hello --timeout=2m"
Enter
Wait+Screen@2m /condition met/
Sleep 1s

Type "cd hello && helm upgrade --install hello . -n hello"
Enter
Wait+Screen@2m /STATUS: deployed/
Sleep 2s

Type "kubectl kmoot crew get hello -n hello"
Enter
Wait+Screen@5m /Ready/
Sleep 2s

Type 'kubectl kmoot conversation ask hello "List the pods in this namespace and their status." -n hello'
Enter
Wait+Screen@10m /READY>\s*$/
Sleep 6s
