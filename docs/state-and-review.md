# State and release review

The active workflow runs only formatting, validation and mock tests. This is a design checklist for a future authorized environment.

1. Bootstrap an S3 bucket outside this VPC stack. Block public access, require encrypted transport, enable encryption and versioning, and restrict access to the assigned state prefix. Use a separate key per environment.
2. Use Terraform 1.10 or newer for native S3 locking. The example below is documentation only. The lab's 1.9.8 runner does not load it.

```hcl
terraform {
  backend "s3" {
    key          = "lab05/network/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
```

Supply the existing bucket name at backend initialization. The role needs access to the state and its .tflock object, including permission to remove the lock. The provider dependency lock file serves a different purpose. It pins software versions and checksums.

3. Keep untrusted pull requests on mock tests. For a trusted plan, restrict the GitHub OIDC trust policy to audience `sts.amazonaws.com` and the exact repository and approved branch or environment subject. Use short-lived credentials, separate plan and apply roles, and protected environment approval. Do not give a public PR job write access.
4. Save a plan privately, review resource addresses and reject unexpected replacements or deletes. Apply only the exact reviewed plan in a separately authorized workflow. Never publish state, raw plans or credentials. Check the subnet associations, routes and VPC ID with the account owner.
5. For teardown review a separate destroy plan. Inspect dependencies and confirm the workspace before approval. Verify removal before retiring backend access. Keep state history outside the destroyed stack.

The zero-budget lab makes no live changes. Its mock resources disappear after testing.
