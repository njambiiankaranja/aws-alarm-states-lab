data "aws_vpc" "default" {
  default = true
}

# Latest Amazon Linux 2023 image, read from the AWS-published parameter
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_security_group" "web" {
  name        = "${var.project_name}-web"
  description = "HTTP in, everything out. No SSH: use Session Manager."
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "All outbound (package installs and Session Manager need it)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "web" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = var.instance_type
  vpc_security_group_ids      = [aws_security_group.web.id]
  iam_instance_profile        = aws_iam_instance_profile.server.name
  associate_public_ip_address = true

  # One-minute CPU data. The alarms use a 60 second period, so basic
  # (5 minute) monitoring would leave most periods empty.
  monitoring = true

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_type = "gp3"
    encrypted   = true
  }

  user_data_replace_on_change = true
  user_data                   = <<-EOF
    #!/bin/bash
    set -x
    dnf install -y nginx
    systemctl enable --now nginx
    echo "<h1>Alarm states lab</h1>" > /usr/share/nginx/html/index.html
    # Optional CPU load tool. If it is missing, the shell loop in the lab
    # steps does the same job.
    dnf install -y stress-ng || echo "stress-ng not available"
  EOF

  tags = {
    Name = "${var.project_name}-web"
  }
}