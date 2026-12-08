terraform {
  required_providers {
    yamlutils = {
      source = "victor/yamlutils"
      # pas de version pinnée : on passe par dev_overrides en local
    }  
  }
}