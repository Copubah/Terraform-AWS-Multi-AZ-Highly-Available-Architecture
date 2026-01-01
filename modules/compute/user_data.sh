#!/bin/bash
set -e

# Update system packages
dnf update -y

# Install Apache web server
dnf install -y httpd

# Get instance metadata
INSTANCE_ID=$(ec2-metadata --instance-id | cut -d " " -f 2)
AVAILABILITY_ZONE=$(ec2-metadata --availability-zone | cut -d " " -f 2)
PRIVATE_IP=$(ec2-metadata --local-ipv4 | cut -d " " -f 2)

# Create a simple web page
cat > /var/www/html/index.html <<EOF
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>${project_name} - ${environment}</title>
    <style>
        body {
            font-family: Arial, sans-serif;
            max-width: 800px;
            margin: 50px auto;
            padding: 20px;
            background-color: #f5f5f5;
        }
        .container {
            background-color: white;
            padding: 30px;
            border-radius: 8px;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
        }
        h1 {
            color: #232f3e;
        }
        .info {
            background-color: #f0f8ff;
            padding: 15px;
            border-left: 4px solid #0073bb;
            margin: 20px 0;
        }
        .info-item {
            margin: 10px 0;
        }
        .label {
            font-weight: bold;
            color: #232f3e;
        }
        .status {
            color: #28a745;
            font-weight: bold;
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>${project_name}</h1>
        <p class="status">Application is running successfully</p>
        
        <div class="info">
            <div class="info-item">
                <span class="label">Environment:</span> ${environment}
            </div>
            <div class="info-item">
                <span class="label">Instance ID:</span> $INSTANCE_ID
            </div>
            <div class="info-item">
                <span class="label">Availability Zone:</span> $AVAILABILITY_ZONE
            </div>
            <div class="info-item">
                <span class="label">Private IP:</span> $PRIVATE_IP
            </div>
        </div>
        
        <p>This instance is part of a highly available Auto Scaling Group deployed across multiple Availability Zones.</p>
    </div>
</body>
</html>
EOF

# Start and enable Apache
systemctl start httpd
systemctl enable httpd

# Configure CloudWatch agent (optional but recommended for production)
# dnf install -y amazon-cloudwatch-agent
