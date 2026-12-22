# What makes a subnet public?

I wanted a way to catch a routing mistake before it reached AWS. A subnet called “private” can still point at the wrong route table, so the tests follow each subnet ID to its table and check where the default route goes.

## The network

```mermaid
flowchart LR
  subgraph A["us-east-1a"]
    PA["public_a · 10.20.1.0/24"]
    IA["private_a · 10.20.11.0/24"]
  end
  subgraph B["us-east-1b"]
    PB["public_b · 10.20.2.0/24"]
    IB["private_b · 10.20.12.0/24"]
  end
  PA --> Public
  PB --> Public
  Public -->|0.0.0.0/0| IGW[Internet gateway]
  IA --> Private[Private table · VPC local route only]
  IB --> Private
```

The VPC is 10.20.0.0/16. Every subnet has an explicit association. Only the public table has a default route to the internet gateway. Automatic public IPv4 assignment is off everywhere. A public route by itself does not give a workload a public address. There are no NAT gateways, instances or Elastic IPs.

## Run the checks

Install Terraform 1.9.8 and Git. The first initialization needs registry access for the AWS provider. No AWS account or credentials are needed for this exercise.

```bash
git clone https://github.com/Umairkhan603/terraform-vpc-routing.git
cd terraform-vpc-routing
terraform fmt -check -recursive
terraform init -backend=false -input=false
terraform validate
terraform test -no-color -verbose
```

- **check_layout** plans against a mocked AWS provider. It checks CIDRs, zone placement and the public-IP setting.
- **verify_connections** uses a mock apply so references resolve to synthetic IDs. It checks the gateway and the associations against the expected tiers.
- **reject_duplicate_zones** deliberately supplies the same zone twice. The expected validation failure counts as a passing test.

To see the check catch a mistake, work in a throwaway copy. In the association resource, replace `aws_route_table.tier[each.value.tier].id` with `aws_route_table.tier["public"].id`. Run the tests again and inspect the failing assertion. Undo the edit before continuing.

## What would change for a live review?

This repository contains real AWS resources in HCL, but the workflow has no cloud credentials, OIDC token permission or live apply step. The mock plan cannot establish account-specific zone availability, IAM permissions, actual packet reachability or drift. No live AWS stack exists to destroy.

A separate, explicitly authorized setup would bootstrap a private, encrypted, versioned S3 bucket first. See [the review notes](docs/state-and-review.md) for locking, GitHub OIDC and teardown. Do not run a normal apply as part of this lab.

## If something fails

- **Missing provider** — let init finish, check registry connectivity, then retry validate. Keep the provider lock file under version control.
- **Zone validation** — supply two distinct standard us-east-1 zone names. This checks their format only.
- **Unexpected replacement** — compare the for_each keys and immutable subnet attributes before approving any real plan. A renamed key can change the resource address.

## Measured result

[Run 51145469855](https://github.com/Umairkhan603/terraform-vpc-routing/actions/runs/51145469855) on revision 43989b8 and the Windows run both passed all three tests. The mock plan reported 13 additions, zero changes and zero deletions. Those additions were one VPC, four subnets, one internet gateway, two route tables, one default route and four associations. The verbose log includes an expected planning failure for the duplicate-zone case.

## Catching a real mistake

In a separate copy I pointed both private subnets at the public table. The layout check still passed because every CIDR and zone was correct. The connection test failed with "A subnet is missing or attached to the wrong route table." The final CI step repeats that experiment in a temporary directory on the disposable runner. It requires that specific failure before it reports success.

The lock file includes Linux and Windows AMD64 checksums. If you change provider versions, regenerate both with Terraform before committing the lock file:

```bash
terraform providers lock -platform=linux_amd64 -platform=windows_amd64
```
