terraform {
  required_version = ">= 1.5.0"

  required_providers {
    virtualbox = {
      source  = "eran132/vbox"
      version = "2.1.1"
    }
  }
}

provider "virtualbox" {}
