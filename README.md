# Coworking analytics

The Flask API reports daily usage and visits per user from a read-only PostgreSQL account.
GitHub release tags trigger CodeBuild, which tests the image and publishes it to private ECR.
A separate deployment command promotes a chosen version to EKS without giving the builder cluster access.

## Release a change

Use [the lab guide](LAB.md) to connect the fork, ECR, CodeBuild and the EKS cluster.
Push reviewed changes to main, then tag that commit with a new semantic version.

```bash
git push origin main
git tag v1.0.0
git push origin v1.0.0
```

After the webhook build succeeds, verify the matching ECR tag and run these commands from the repository root.

```bash
export AWS_REGION=us-east-1 CLUSTER=coworking-lab
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER"
bash scripts/deploy.sh 1.0.0
bash scripts/verify.sh
kubectl -n coworking port-forward svc/coworking 5153:5153
```

Query [daily usage](http://localhost:5153/api/reports/daily_usage) or [user visits](http://localhost:5153/api/reports/user_visits) through the local tunnel.
Both services stay inside the cluster.
The Helm chart seeds a disposable database when the database pod is created, so replacing that pod discards changes.
The deployment script generates passwords in memory on first use and injects only the reader password into the API.

## Operations

Readiness checks the tokens table while liveness writes a health message every 15 seconds to the application logs.
Use CloudWatch Container Insights to correlate failures with the release time.
To roll back, run the deployment command with the previous ECR version and repeat verification.
Restart the API deployment after changing environment settings because running processes keep their original values.

## Resource allocation

The API requests 100m CPU and 128 MiB of memory, with limits of 500m and 384 MiB.
PostgreSQL requests 150m and 256 MiB, with limits of 750m and 512 MiB.
Adjust these starting values after measuring peak memory and CPU throttling.

## Instance choice

One x86 t3.medium offers two vCPUs and 4 GiB for the small dataset, API and cluster agents.
Its burstable CPU suits intermittent lab requests.

## Cost control

ClusterIP services avoid a dedicated public load balancer.
Keep only required image versions, limit log retention and delete the lab cluster as soon as evidence is saved.
