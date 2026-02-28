# pearl-jobtest

This exercise simulates a common SRE task: taking a small, well-behaved application and making it ready to run in a production environment.
-​ Timebox: `2–3 hours​`
-​ Scope: `Design-focused; partial implementation is fine​`
-​ Application: [A single Dockerized app (provided via GitHub)​](https://github.com/pearlscore/drafty-bird)

---

## Table of Contents

0. [Overview](#overview)
1. [Architecture](#architecture)
2. [Health Model](#health-model)
3. [Deployment Strategy](#deployment-strategy)
4. [Autoscaling](#autoscaling)
5. [Failure Handling](#failure-handling)
6. [Observability](#observability)
7. [Assumptions](#assumptions)
8. [Design Trade-offs](#design-trade-offs)
9. [If I Had More Time](#if-i-had-more-time)
10. [Conclusion](#conclusion)

---

## Overview

This project deploys Drafty Bird on AWS using Terraform and GitHub Actions.

The design prioritizes reliability, safe deployments, and controlled scalability within realistic scope and time constraints.

---

## Architecture

### Overview
- VPC across two AZs
- Public subnets (ALB)
- Private subnets (ECS Fargate)
- Single NAT Gateway
- Application Load Balancer
- ECS Service (desired: 3)
- ECR (immutable images)
- CloudWatch Logs
- Target-tracking autoscaling

Traffic:

Internet → ALB → ECS → Fargate Tasks

Only the ALB is publicly exposed.

### Architecture Diagrams (C4 Model)

#### Level 1 - System Context
``` mermaid
flowchart LR
    User["User"]
    
    Drafty["Drafty Bird System (Hosted on AWS)"]
    
    GitHub["GitHub Actions (CI/CD)"]
    ECR["Amazon ECR (Container Registry)"]
    CloudWatch["CloudWatch (Logs & Metrics)"]

    User -->|"HTTP via ALB"| Drafty
    GitHub -->|"Deploy via OIDC"| Drafty
    Drafty -->|"Pull Images"| ECR
    Drafty -->|"Emit Logs & Metrics"| CloudWatch
```

#### Level 2 – Container Diagram
```mermaid
flowchart TB

    subgraph AWS["AWS Cloud"]
        subgraph VPC["VPC (2 Availability Zones)"]
            
            subgraph Public["Public Subnets"]
                ALB["Application Load Balancer (HTTP + /readyz checks)"]
            end

            subgraph Private["Private Subnets"]
                ECS["ECS Service (Fargate)
                Desired: 3
                Auto Scaling (CPU 60%)"]
            end

            NAT["NAT Gateway"]
        end

        ECR["Amazon ECR"]
        CW["CloudWatch Logs & Metrics"]
    end

    User["User"]

    User -->|"HTTP"| ALB
    ALB -->|"Forward Traffic"| ECS
    ECS -->|"Pull Image"| ECR
    ECS -->|"Logs & Metrics"| CW
    ECS -->|"Outbound Internet"| NAT
```

---

## Health Model

**Container Liveness – `/healthz`**
- Managed by ECS
- Restarts unhealthy containers

**Load Balancer Readiness – `/readyz`**
- Managed by ALB
- Removes unhealthy tasks from traffic

This separation isolates container lifecycle from traffic routing.

---

## Deployment Strategy

- GitHub Actions with OIDC
- Immutable image tags (Git SHA)
- Task definition rendering
- Rolling updates
- ECS Deployment Circuit Breaker enabled
- `wait-for-service-stability = true`

If a deployment fails health checks, ECS automatically rolls back.

---

## Autoscaling

- Metric: ECSServiceAverageCPUUtilization
- Target: 60%
- Min: 2
- Max: 6
- Desired: 3

CPU scaling chosen for simplicity.  
Latency or RPS-based scaling would be preferable in high-traffic production systems.

---

## Failure Handling

**Task crash** → ECS restart  
**Unhealthy revision** → Automatic rollback  
**Traffic spike** → Scale out  
**Chaos mode enabled** → Validates health, scaling, rollback behavior  

---

## Observability

### Logs

- CloudWatch Logs for container output
- Log retention explicitly managed via Terraform
- Used for debugging runtime errors and application behavior

### Metrics

Collected via native ECS and ALB metrics:

- ECSServiceAverageCPUUtilization
- ECSServiceAverageMemoryUtilization
- RunningTaskCount vs DesiredTaskCount
- ALB HealthyHostCount / UnhealthyHostCount
- TargetResponseTime (latency)
- HTTPCode_Target_5XX_Count

These metrics enable detection of:

- Resource saturation
- Task instability
- Deployment failures
- Traffic anomalies
- Elevated error rates

### Tracing

The application emits OpenTelemetry traces.

In a production environment:
- An AWS Distro for OpenTelemetry (ADOT) sidecar would collect traces
- Traces would be exported to AWS X-Ray

Tracing would allow:

- Latency breakdown per request
- Identification of slow dependencies
- Visualization of failure propagation

### Example Alerts

Example alerts that would be configured:

- CPU utilization > 80% for sustained period
- ALB UnhealthyHostCount > 0
- 5XX rate above baseline threshold
- Deployment failure detected
- RunningTaskCount < DesiredTaskCount

These alerts would notify via Slack or PagerDuty in a production system.

---

## Assumptions

- GitHub repository is protected with branch protection rules.
- OIDC trust relationship between GitHub and AWS is properly configured.
- The application emits OpenTelemetry traces.
- AWS account baseline (IAM permissions, backend state resources) is pre-provisioned.

---

## Design Trade-offs

The following decisions were intentionally made to balance reliability, clarity, and scope:

- **Single NAT Gateway**  
  Chosen for cost and simplicity. In production, one NAT per AZ would eliminate cross-AZ dependency.

- **SQLite on Ephemeral Storage**  
  Suitable for demonstration purposes. In production, this would be replaced with RDS or persistent storage (EFS).

- **CPU-based Autoscaling**  
  Selected for simplicity. Request-based or latency-based scaling would provide more accurate elasticity under real load.

- **HTTP Only (No TLS Termination)**  
  HTTPS and ACM integration were excluded to reduce complexity within time constraints.

- **Flat Terraform Structure (No Reusable Modules)**  
  Resources are organized by domain for clarity. In a multi-service environment, reusable modules would be introduced.

- **Basic Observability (CloudWatch Only)**  
  In production, OpenTelemetry + ADOT collector + tracing backend (e.g., X-Ray) would be implemented.

---

## If I Had More Time

The current architecture is intentionally simple and appropriate for a single service.

Many of the following improvements would only make sense in a multi-service, platform-oriented environment rather than for a standalone application.

### Platform-Level Evolution

If this were part of a broader platform supporting multiple services, I would consider:

- Migrating from ECS to EKS to enable standardized workload management.
- Deploying a shared observability stack (Prometheus, Alertmanager, Grafana).
- Using OpenTelemetry Collector + Jaeger to avoid vendor lock-in.
- Introducing GitOps (ArgoCD) for declarative delivery.

These investments become valuable when amortized across multiple workloads.

### Security & Governance

In a larger environment, I would introduce:

- Container hardening (distroless images, image signing with Cosign).
- CI pipeline security scanning (Trivy, Hadolint, KICS).
- Terraform policy enforcement (Checkov, TFLint).
- Cost visibility tools (Infracost).
- Kubernetes policy enforcement (Kyverno).

These controls are essential at scale but would add unnecessary complexity to this scoped implementation.

### Scalability & High Availability

- NAT Gateway per AZ.
- Multi-region deployment strategy.
- Request-rate or latency-based scaling (e.g., KEDA).
- Managed database (RDS) replacing SQLite.

Such improvements increase resilience but were intentionally excluded to keep the solution proportional to the problem.

---

## Conclusion

The solution reflects pragmatic reliability engineering, balancing proportional complexity, operational clarity, and controlled scalability.
