# Seven required screenshots

Save these as PNGs in this folder. Keep the command, output, status and version legible. Do not expose passwords, session links or credentials.

| Filename | Capture |
| --- | --- |
| 01-codebuild.png | Successful CodeBuild run with webhook trigger, tag and the log line confirming the published ECR image. Expand the log and zoom out if needed. |
| 02-ecr.png | Private ECR repository coworking with the matching three-part tag, digest and push time. |
| 03-services.png | `kubectl -n coworking get svc` showing coworking on 5153 and postgres on 5432. |
| 04-pods.png | `kubectl -n coworking get pods` showing both pods Running and 1/1 Ready. |
| 05-postgres.png | `kubectl -n coworking describe svc postgres` including port, selector and live endpoint. |
| 06-deployment.png | `kubectl -n coworking describe deployment coworking` with the ECR image, desired and available counts, and successful rollout. |
| 07-cloudwatch.png | CloudWatch Container Insights application logs with pod names, timestamps, repeated health messages and successful requests. |

In CloudWatch Logs Insights select the group `/aws/containerinsights/coworking-lab/application` for your cluster and the last 15 minutes. Allow a few minutes for delivery. Keep the full application stream visible so errors are not filtered out.

```text
fields @timestamp, kubernetes.pod_name, log
| filter kubernetes.namespace_name = "coworking" and kubernetes.container_name = "coworking"
| sort @timestamp desc
| limit 40
```

Check at least two liveness intervals and resolve any errors before capture. If fields are missing, inspect @message and confirm Fluent Bit is running on the node.
