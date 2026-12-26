# Udacity lab runbook

Use Bash in the Linux classroom workspace with Git, Python 3.8+, AWS CLI v2, eksctl, Helm 3 and kubectl. Use the temporary course account only. Keep the total course spend under $25, check remaining credits and remove resources before leaving the lab. Do not include personal details in AWS resource names or tags.

## 1 · Prepare the fork

Fork [Udacity’s starter](https://github.com/udacity/cd12355-microservices-aws-kubernetes-project-starter/fork) and clone your fork using an authenticated GitHub connection. This kit is based on upstream commit `b66d3b24c7aa0cf733f978a0f386a3e8c688f701`. From the root of the cloned fork, extract the kit over the starter, preserving the hidden files.

```bash
unzip -o /path/to/Coworking-Deploy-Kit.zip
git remote -v
git add .dockerignore .gitignore Dockerfile buildspec.yml README.md LAB.md analytics db deployment scripts screenshots/README.md
git diff --cached --stat
git commit -m "Build and deploy the coworking analytics API on EKS"
git push origin main
```

Keep credentials outside the checkout. The starter's deployment-local examples are unused. The release build uses only the root Dockerfile and analytics sources.

## 2 · Register the image pipeline before provisioning EKS

Launch the course Cloud Gateway and use its authorized CLI session. Check the account shown by STS against the classroom console. If it differs, stop.

```bash
export AWS_REGION=us-east-1 AWS_DEFAULT_REGION=us-east-1 CLUSTER=coworking-lab
aws sts get-caller-identity
aws ecr create-repository --repository-name coworking --image-tag-mutability IMMUTABLE
```

If the repository already exists, check its owner and settings before reusing it. In CodeBuild create a build project called `coworking-build` in the same region.

| Setting | Value |
| --- | --- |
| Source | GitHub connection authorized for your fork, full source checkout |
| Primary source webhook | Rebuild on code change, single build |
| One filter group, both conditions | Event `PUSH` and `HEAD_REF` regex `^refs/tags/v[0-9]+[.][0-9]+[.][0-9]+$` |
| Environment | Managed Linux x86_64 standard image with Docker and AWS CLI, EC2 compute, privileged mode |
| Build specification | Use repository file `buildspec.yml` |
| Artifacts and logs | No file artifacts, enable CloudWatch build logs |
| Role | Lab-approved CodeBuild role with log permissions and the ECR actions below |

Use a connection with webhook access. Only trusted maintainers should push release tags. Give the builder `ecr:GetAuthorizationToken` on * and the following actions on `arn:aws:ecr:us-east-1:ACCOUNT_ID:repository/coworking`, replacing ACCOUNT_ID with the lab account number.

```text
ecr:BatchCheckLayerAvailability
ecr:InitiateLayerUpload
ecr:UploadLayerPart
ecr:CompleteLayerUpload
ecr:PutImage
ecr:BatchGetImage
ecr:GetDownloadUrlForLayer
```

Push the release tag once the webhook is active. A manual build lacks the webhook reference required by the buildspec.

```bash
git tag v1.0.0
git push origin v1.0.0
# After CodeBuild succeeds
aws ecr describe-images --repository-name coworking --image-ids imageTag=1.0.0
```

Capture screenshots 01 and 02 now. For a corrected build use a fresh patch tag, then deploy that exact version without the v prefix. If no build appears, inspect the GitHub webhook delivery and the tag filter in the same group.

## 3 · Start one lab node and enable logs

Prefer an existing course-provided EKS cluster with a suitable x86 node. Set CLUSTER to its name and skip creation if present. Only run the following creation command if the lab permits it and you have checked the budget. It creates billable resources, including a control plane. Public-subnet nodes need an outbound path to pull images.

```bash
aws eks list-clusters
# Only for a new, dedicated classroom cluster
eksctl create cluster --name "$CLUSTER" --region "$AWS_REGION" --managed \
  --nodegroup-name lab-workers --node-type t3.medium --nodes 1 \
  --nodes-min 1 --nodes-max 1 --vpc-nat-mode Disable
```

For either cluster, configure access and check the add-ons. Use a kubectl client within one minor version of the server.

```bash
aws eks update-kubeconfig --name "$CLUSTER" --region "$AWS_REGION"
kubectl version
kubectl get nodes
aws eks list-addons --cluster-name "$CLUSTER"
```

For a new dedicated cluster only, if observability is absent, use the lab-approved CloudWatch permissions. The example below uses the new node group role and requires permission to attach the managed policy. On a shared cluster use the course-provided add-on identity instead. Do not change a shared role.

```bash
ROLE_ARN=$(aws eks describe-nodegroup --cluster-name "$CLUSTER" --nodegroup-name lab-workers --query nodegroup.nodeRole --output text)
aws iam attach-role-policy --role-name "${ROLE_ARN##*/}" \
  --policy-arn arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy
aws eks create-addon --cluster-name "$CLUSTER" --addon-name amazon-cloudwatch-observability
aws eks wait addon-active --cluster-name "$CLUSTER" --addon-name amazon-cloudwatch-observability
kubectl -n amazon-cloudwatch get pods
```

If the lab denies an operation, use its assigned role or ask course support. Avoid creating long-lived administrator keys. Check that the node role can pull from private ECR.

## 4 · Deploy and inspect

```bash
bash scripts/deploy.sh 1.0.0
bash scripts/verify.sh
kubectl -n coworking logs deployment/coworking --tail=15
```

The script checks the account, cluster context and ECR tag, generates a Secret only if absent, mounts the ordered SQL files as a ConfigMap, and waits for PostgreSQL before rolling out the API. Run it from this kit instead of applying the template directory directly. No real passwords belong in YAML or screenshots.

Both reports should return HTTP 200. The fixture has 1,000 users, 2,500 tokens and 1,239 used tokens. For a failed rollout inspect `kubectl -n coworking get events --sort-by=.lastTimestamp` and logs for each deployment. An image pull failure typically warrants checking the tag, node permissions and outbound networking. The Seed ConfigMap is consumed only by a fresh database. To re-seed after editing SQL, replace the database pod only if its disposable contents may be lost.

## 5 · Capture evidence and package

Follow [the screenshot list](screenshots/README.md). Save the images locally before teardown. Inspect each image for readability and credentials. Run the packager from the same extracted kit after adding all seven PNGs.

```bash
python3 scripts/package.py
```

Review Coworking-Submission.zip before uploading it. The packager checks PNG signatures and archive integrity, while you verify the screenshot contents. Keep your archive outside the temporary workspace.

## 6 · Stop charges

Only delete resources dedicated to this exercise. Removing the namespace destroys the seeded database. On a shared cluster leave the cluster, shared roles and add-ons intact.

```bash
kubectl delete namespace coworking
# Only if you created this cluster and attached this policy above
aws iam detach-role-policy --role-name "${ROLE_ARN##*/}" \
  --policy-arn arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy
eksctl delete cluster --name "$CLUSTER" --region "$AWS_REGION" --wait
```

Remove the project webhook, CodeBuild project, dedicated ECR images and repository, lab-only log groups and project-specific permissions when no longer needed. Check CloudFormation for failed deletions and the EC2 console for remaining nodes, volumes and network resources. Verify usage in Cost Explorer from enrollment onward.

References · [CodeBuild webhook filters](https://docs.aws.amazon.com/codebuild/latest/userguide/github-webhook.html) · [ECR build example](https://docs.aws.amazon.com/codebuild/latest/userguide/sample-docker.html) · [CloudWatch EKS add-on](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/install-CloudWatch-Observability-EKS-addon.html)
