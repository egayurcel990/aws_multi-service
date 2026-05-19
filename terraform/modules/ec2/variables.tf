variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "instance_type" {
  type = string
}

variable "ami_id" {
  type = string
}

variable "key_pair_name" {
  type = string
}

variable "my_ip_cidr" {
  type = string
}

variable "existing_instance_profile_name" {
  type    = string
  default = ""
}
