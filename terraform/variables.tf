variable "region"         { type = string  default = "ap-south-1" }
variable "instance_type"  { type = string  default = "t2.micro" }
variable "key_name"       { type = string }               # existing Key Pair name
variable "name_prefix"    { type = string  default = "jenkins-iac" }
variable "ami_id"         { type = string  default = "" }  # leave blank to use lookup
variable "allowed_cidr"   { type = string  default = "0.0.0.0/0" } # demo
