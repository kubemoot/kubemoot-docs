# The quickstart: an empty kind cluster to a crew answering a question.
# The one install path: the download script, then kubectl kmoot install. The cluster is created here,
# so Docker, kind, kubectl and helm must be on PATH.
# The waits are long in real time, so the recording plays back faster than it ran.
# Render with `make recordings`.
Output static/recordings/quickstart.gif
Output static/recordings/quickstart.webm
Source tapes/settings.tape
Set PlaybackSpeed 6

Hide
Type "export PS1='READY> ' && clear"
Enter
Show

Type "kind create cluster --name kubemoot"
Enter
Wait+Screen@5m /Have a nice day/
Sleep 1s

Type "curl -fsSL https://kubemoot.org/get-kmoot | sh -s -- --plain --yes --context kind-kubemoot --model-server cpu"
Enter
Wait+Screen@45m /READY>\s*$/
Sleep 8s
