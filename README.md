# K8s cluster
This is the infrastructure code to setup a k8s cluster, using Docker, Talos, Tailscale and Cloudflare Tunnels.

It works by spawning containers on both your local system and remote systems and joining them into a single cluster via. Tailscale.

## Prerequisites
Docker
A tailscale account
Install tailscale on your system, but the target remotes do not need tailscale installed.
Create an oauth key with permissions core:read, auth_keys where auth_keys need the ci tag attached

## Code structure
The configuration for the cluster is split into 2 parts, the cluster provisioning and the kubenetes

## Setup
Go into the provisioning/main.tf and modify it to fit your node topology, either running all nodes on a single machine or spreding them out on multiple machines.

*Note, when modifying a node, it is best to comment it out, apply the config to completely remove it and then make the change and uncomment it, otherwise the ip addresses are stale and point to the old node*

Then run terraform init and terraform apply

Finally go back to the root directory, and run "talosctl dashboard --talosconfig ./talosconfig" to see the progress.

Then run export KUBECONFIG=kube_conf, and then you are able to use kubectl to do stuff.


   quay.io/cilium/operator-generic:v1.18.1@sha256:97f4553afa443465bdfbc1cc4927c93f16ac5d78e4dd2706736e7395382201bc: 1
mathiasgredal@MacBookAir k8s-cluster % cilium install \                                                    
    --set ipam.mode=kubernetes \
    --set kubeProxyReplacement=true \
    --set securityContext.capabilities.ciliumAgent="{CHOWN,KILL,NET_ADMIN,NET_RAW,IPC_LOCK,SYS_ADMIN,SYS_RESOURCE,DAC_OVERRIDE,FOWNER,SETGID,SETUID}" \
    --set securityContext.capabilities.cleanCiliumState="{NET_ADMIN,SYS_ADMIN,SYS_RESOURCE}" \
    --set cgroup.autoMount.enabled=false \
    --set cgroup.hostRoot=/sys/fs/cgroup \
    --set k8sServiceHost=100.84.69.15 \
    --set k8sServicePort=6443 \
    --set gatewayAPI.enabled=true \
    --set gatewayAPI.enableAlpn=true \
    --set gatewayAPI.enableAppProtocol=true

Then untaint the control plane: kubectl taint nodes --all node-role.kubernetes.io/control-plane- 