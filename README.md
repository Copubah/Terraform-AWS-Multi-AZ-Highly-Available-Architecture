# AWS High Availability Infrastructure with Terraform

Production-ready, modular Terraform infrastructure for deploying a highly available web application on AWS.

## Architecture Overview

This infrastructure deploys a fault-tolerant web application across multiple Availability Zones in us-east-1:

- Custom VPC with public and private subnets across 3 AZs
- Application Load Balancer in public subnets
- Auto Scaling Group with EC2 instances in private subnets
- NAT Gateways for outbound internet access from private subnets
- Security groups following least privilege principles
- Health checks and automatic instance replacement

## Architecture Diagram

```
                                    Internet
                                       |
                                       |
                        +--------------+---------------+
                        |    Internet Gateway         |
                        +--------------+---------------+
                                       |
                    +------------------+-------------------+
                    |                                      |
         +----------+----------+              +------------+-----------+
         |  Public Subnet 1    |              |  Public Subnet 2       |
         |  (us-east-1a)       |              |  (us-east-1b)          |
         |                     |              |                        |
         |  +-------------+    |              |   +-------------+      |
         |  | NAT Gateway |    |              |   | NAT Gateway |      |
         |  +-------------+    |              |   +-------------+      |
         +----------+----------+              +------------+-----------+
                    |                                      |
         +----------+----------+              +------------+-----------+
         |  Public Subnet 3    |              |                        |
         |  (us-east-1c)       |              |                        |
         |                     |       +------+--------+               |
         |  +-------------+    |       |               |               |
         |  | NAT Gateway |    |       |      ALB      |               |
         |  +-------------+    |       | (Multi-AZ)    |               |
         +----------+----------+       +------+--------+               |
                    |                         |                        |
                    +-------------------------+------------------------+
                                              |
                    +-------------------------+------------------------+
                    |                         |                        |
         +----------+----------+    +---------+---------+   +----------+----------+
         | Private Subnet 1    |    | Private Subnet 2  |   | Private Subnet 3    |
         | (us-east-1a)        |    | (us-east-1b)      |   | (us-east-1c)        |
         |                     |    |                   |   |                     |
         | +-------+ +-------+ |    | +-------+         |   | +-------+           |
         | | EC2   | | EC2   | |    | | EC2   |         |   | | EC2   |           |
         | +-------+ +-------+ |    | +-------+         |   | +-------+           |
         +---------------------+    +-------------------+   +---------------------+
                    |                         |                        |
                    +-------------------------+------------------------+
                                              |
                                      Auto Scaling Group
                                    (Min: 2, Max: 6, Desired: 3)


Traffic Flow:
1. User requests hit the Application Load Balancer
2. ALB performs health checks and distributes traffic across healthy instances
3. EC2 instances in private subnets process requests
4. Instances access internet via NAT Gateways for updates
5. Auto Scaling Group maintains desired capacity across AZs

Failure Scenarios:
- AZ Failure: ALB stops routing to failed AZ, ASG launches instances in healthy AZs
- Instance Failure: Health checks detect failure, ASG terminates and replaces instance
- NAT Gateway Failure: Only affects instances in that AZ, other AZs continue operating
```

## High Availability Design

The architecture survives AZ failures through:

1. Multi-AZ deployment: Resources distributed across 3 Availability Zones
2. Load balancing: ALB distributes traffic across healthy instances in multiple AZs
3. Auto Scaling: Maintains desired capacity even if instances fail
4. Health checks: ALB and ASG health checks detect and replace unhealthy instances
5. Redundant NAT: NAT Gateway in each AZ prevents single point of failure

If an entire AZ fails, the ALB stops routing to instances in that AZ and the Auto Scaling Group launches replacement instances in healthy AZs.

## Module Structure

- vpc: Network foundation with subnets, route tables, internet gateway, NAT gateways
- security: Security groups for ALB and application instances
- alb: Application Load Balancer with target group and listeners
- compute: Auto Scaling Group with launch template and scaling policies

## Prerequisites

- Terraform >= 1.0
- AWS CLI configured with appropriate credentials
- AWS account with permissions to create VPC, EC2, ALB, and related resources

## Quick Start

```bash
# Deploy infrastructure
./deploy.sh

# Check health status
./scripts/check-health.sh

# Test high availability failover
./scripts/test-failover.sh

# Update Auto Scaling capacity
./scripts/update-capacity.sh

# Destroy infrastructure
./destroy.sh
```

## Manual Deployment

```bash
# Initialize Terraform
terraform init

# Review planned changes
terraform plan

# Deploy infrastructure
terraform apply

# Retrieve ALB DNS name
terraform output alb_dns_name

# Test the application
curl http://$(terraform output -raw alb_dns_name)

# Destroy infrastructure
terraform destroy
```

## Available Scripts

- deploy.sh: Automated deployment with validation and confirmation
- destroy.sh: Safe infrastructure destruction with confirmation
- scripts/check-health.sh: Check Auto Scaling Group and instance health
- scripts/test-failover.sh: Test high availability by terminating an instance
- scripts/update-capacity.sh: Dynamically adjust Auto Scaling Group capacity

## Extending to Multi-Region Disaster Recovery

To extend this architecture for multi-region DR:

1. Replicate infrastructure in secondary region using same modules
2. Implement Route 53 health checks and failover routing policies
3. Use S3 cross-region replication for static assets
4. Implement database replication (RDS read replicas or Aurora Global Database)
5. Use AWS Backup for cross-region backup replication
6. Implement CI/CD pipeline to deploy to both regions
7. Consider active-active vs active-passive based on RTO/RPO requirements
8. Use CloudWatch cross-region dashboards for unified monitoring

Key considerations:
- Data consistency and replication lag
- Cost of running duplicate infrastructure
- Failover automation vs manual intervention
- Regular DR testing and runbooks

## Customization

Key variables to modify in terraform.tfvars:

- project_name: Prefix for resource naming
- environment: Environment identifier (dev, staging, prod)
- vpc_cidr: VPC CIDR block
- instance_type: EC2 instance type
- min_size, max_size, desired_capacity: Auto Scaling parameters

## Security

- ALB accepts traffic only on port 80 (HTTPS can be added with ACM certificate)
- Application instances accept traffic only from ALB
- Instances in private subnets with no direct internet access
- Outbound internet access through NAT Gateways for updates
- Security groups follow least privilege principle

## Cost Optimization

- Use t3.micro instances for development
- Consider Reserved Instances or Savings Plans for production
- Right-size instance types based on actual usage
- Use single NAT Gateway in non-production environments
- Implement auto-scaling policies based on metrics

## Monitoring and Maintenance

- CloudWatch metrics for ALB and EC2 instances
- ALB access logs (can be enabled)
- VPC Flow Logs (can be enabled)
- Regular AMI updates and instance refresh
- Review and update security groups periodically
