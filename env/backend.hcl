bucket         = "your-terraform-state-buckets2"
key            = "ecs-blue-green/dev/terraform.tfstate"
region         = "ap-south-1"
#dynamodb_table = "terraform-state-lock"
encrypt        = true
use_lockfile   = true
profile        = "own"
