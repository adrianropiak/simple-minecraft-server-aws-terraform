Simple minecraft hosting on AWS

Before you start you need to have an AWS account, Terraform and AWS CLI installed

Open terminal and type "aws configure"
Enter your AWS access key and secret key
Remove access_key and secret_key from terraform.tf if they are there
Do not upload your real keys to GitHub

Server will work in Frankfurt
You need a default VPC in Frankfurt
Minecraft version: 1.21.11 

You need to open terminal in this folder and type "terraform init"
Then you type "terraform apply"

Next you will be asked about disk size in GB
Choose how much space you want for your Minecraft server


Next you will be asked about instance type:
Available:
t3.nano - RAM: 0.5 GB, CPU: 2 vCPU
t3.micro - RAM: 1 GB, CPU: 2 vCPU
t3.small - RAM: 2 GB, CPU: 2 vCPU
t3.medium - RAM: 4 GB, CPU: 2 vCPU
t3.large - RAM: 8 GB, CPU: 2 vCPU
t3.xlarge - RAM: 16 GB, CPU: 4 vCPU
t3.2xlarge - RAM: 32 GB, CPU: 8 vCPU

Use t3.medium or bigger
The script will set Minecraft RAM based on your instance type

Finally the console will display your IP
Wait a few minutes for the server to install
Use this IP in Minecraft Java Edition

If you want to delete the server type "terraform destroy"
This will also delete your Minecraft world

Estimated cost per month:
t3.nano + static IP + system disk - $8.98/month
t3.micro + static IP + system disk - $13.36/month
t3.small + static IP + system disk - $22.12/month
t3.medium + static IP + system disk - $39.64/month
t3.large + static IP + system disk - $74.68/month
t3.xlarge + static IP + system disk - $144.76/month
t3.2xlarge + static IP + system disk - $284.92/month

Additional costs:

Minecraft disk (gp2) - $0.119/GB/month
Data transfer - first 100 GB/month free (shared aws limit)
Extra CPU credits (unlimited mode) - $0.05/vCPU hour

Prices include an 8 GB system disk
Taxes are not included
Prices are estimates and can change 