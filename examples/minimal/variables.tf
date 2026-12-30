variable "loc" {
  description = "Outfix: short Google Cloud region code used in resource names (for example euw2)."
  type        = string
  default     = "euw2"
}

variable "regions" {
  description = "Map of short region codes to Google Cloud region names."
  type        = map(string)
  default = {
    euw1 = "europe-west1"
    euw2 = "europe-west2"
    eun1 = "europe-north1"
    use1 = "us-east1"
  }
}

variable "short" {
  description = "Infix: short product code used in resource names."
  type        = string
  default     = "ldo"
}
