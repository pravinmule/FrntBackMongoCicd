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
resource "aws_instance" "frontend" {
    ami           = var.ami_id
    instance_type = var.instance_type
    subnet_id     = aws_subnet.public.id
    vpc_security_group_ids = [aws_security_group.frontend_sg.id]
    associate_public_ip_address = true
    tags = {
        Name = "frontend-instance"
    }
  
}

resource "aws_instance" "backend" {
    ami           = var.ami_id
    instance_type = var.instance_type
    subnet_id     = aws_subnet.public.id
    vpc_security_group_ids = [aws_security_group.backend_sg.id]
    associate_public_ip_address = true
    tags = {
        Name = "backend-instance"
    }
  
}