
#!/bin/bash

# Get component and environment from command-line arguments.
component=$1
environment=$2
app_version=$3

# Install Ansible.
dnf install ansible -y

# Move to the EC2 user's home directory.
cd /home/ec2-user

# Clone the Ansible repository.
git clone https://github.com/MvvsnmDevops4122/roboshop-ansible-v3.git

# Move into the Ansible repository.
cd roboshop-ansible-v3

# Pull the latest changes from the Git repository.
git pull

# Run the Ansible playbook for the specified component and environment.
ansible-playbook -e component=$component -e env=$environment -e app_version=$app_version main.yaml
