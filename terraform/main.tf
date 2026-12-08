resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "main-vpc"
  }
}
resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  map_public_ip_on_launch = true
  availability_zone = "ap-south-1a"
  tags = {
    Name = "public-subnet"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags = {
    Name = "main-igw"
  }
}
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
}

  tags = {
    Name = "public-route-table"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}
resource "aws_instance" "backend" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.backend_sg.id]
  associate_public_ip_address = true

  user_data = <<-EOF
    #!/bin/bash
    set -e

    dnf update -y
    dnf install -y nodejs22 git

    npm install -g pm2

    mkdir -p /home/ec2-user/app
    cd /home/ec2-user

    git clone https://github.com/pravinmule/TodoReactNodeExpress.git

    cd /home/ec2-user/TodoReactNodeExpress/backend
    npm install

    # MongoDB connection string must be configured here securely
    chown -R ec2-user:ec2-user /home/ec2-user/TodoReactNodeExpress

    # Start the backend with PM2
    runuser -l ec2-user -c \
      'cd /home/ec2-user/TodoReactNodeExpress/backend && pm2 start server.js --name todo-backend'
  EOF

  tags = {
    Name = "backend-instance"
  }
}

resource "aws_instance" "frontend" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.frontend_sg.id]
  associate_public_ip_address = true

  user_data = <<-EOF
    #!/bin/bash
    set -e

    dnf update -y
    dnf install -y nodejs22 git nginx

    cd /home/ec2-user
    git clone https://github.com/pravinmule/TodoReactNodeExpress.git

    cd /home/ec2-user/TodoReactNodeExpress/frontend
    npm install
    npm run build

    # Copy React production files to Nginx directory
    rm -rf /usr/share/nginx/html/*
    cp -r build/* /usr/share/nginx/html/

    # Configure Nginx
    cat > /etc/nginx/conf.d/todo.conf <<'NGINX'
    server {
        listen 80;
        server_name _;

        root /usr/share/nginx/html;
        index index.html;

        location / {
            try_files $uri $uri/ /index.html;
        }

        location /api/ {
            proxy_pass http://${aws_instance.backend.private_ip}:5000;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
        }
    }
    NGINX

    systemctl enable nginx
    systemctl restart nginx
  EOF

  tags = {
    Name = "frontend-instance"
  }
}
