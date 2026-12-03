# Les variables d'entrée du projet. Changez-les dans terraform.tfvars, jamais dans ce fichier.
# regex, can, contains, cidrnetmask : des fonctions intégrées à Terraform (on ne peut pas en écrire soi-même).
variable "prefixe" {
  description = "Prefixe applique au nom de toutes les ressources"
  type        = string
  default     = "labo"

  validation {
    # regex : le texte doit suivre ce motif ; can() rend faux au lieu d'une erreur
    condition     = can(regex("^[a-z0-9-]{2,12}$", var.prefixe))
    error_message = "Minuscules, chiffres et tirets, entre 2 et 12 caracteres."
  }
}


# Région Azure où tout est créé (canadacentral : Toronto)
# Si Azure refuse la région (RequestDisallowedByAzure), essayez dans l'ordre :
# canadaeast, eastus, eastus2, centralus, westus2 (ligne region = "..." dans region.auto.tfvars)
variable "region" {
  description = "Region Azure"
  type        = string
  default     = "canadacentral"
}

# Taille de la machine : processeur et mémoire (Standard_B1s : 1 processeur, 1 Go)
# Si Azure refuse la taille (SkuNotAvailable ou quota), essayez Standard_B1ms, puis Standard_B2s
# (ligne taille_vm = "..." dans region.auto.tfvars)

# Compte créé sur la machine Linux
variable "utilisateur_admin" {
  description = "Nom du compte administrateur de la machine"
  type        = string
  default     = "azureuser"
}

# Clé publique SSH de vm1, déposée sur la machine (~ = votre dossier personnel)
variable "chemin_cle_publique" {
  description = "Chemin de la cle publique SSH a deposer sur la machine"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

# Configure your own trusted SSH source CIDRs.
variable "plages_ssh" {
  description = "Trusted SSH source CIDRs (configure explicitly)"
  # list(string) : une liste de textes
  type    = list(string)
  default = []

  validation {
    condition = alltrue([for cidr in var.plages_ssh : can(cidrnetmask(cidr)) && !endswith(cidr, "/0")])
    error_message = "Specify valid IPv4 CIDRs; unrestricted /0 is not allowed."
  }
}

# Optional additional trusted IPv4 source CIDR.
variable "adresse_source_ssh" {
  description = "Adresse publique ajoutee aux plages, en notation CIDR (203.0.113.7/32). Trouvez-la avec : curl -4 -s ifconfig.me"
  type        = string
  default     = ""

  validation {
    # Vide, ou une notation CIDR valide ; 0.0.0.0/0 (tout Internet) est refusé
    # cidrnetmask échoue si le texte n'est pas un CIDR valide ; can() change cet échec en faux
    condition     = var.adresse_source_ssh == "" || (can(cidrnetmask(var.adresse_source_ssh)) && var.adresse_source_ssh != "0.0.0.0/0")
    error_message = "Attendu une notation CIDR, par exemple 203.0.113.7/32. 0.0.0.0/0 ouvrirait le port a tout Internet."
  }
}

variable "environnements" {
  description = "Environnements a creer"
  type = map(object({
    reseau      = string
    sous_reseau = string
    taille_vm   = string
  }))
  default = {
    dev = {
      reseau      = "10.40.0.0/16"
      sous_reseau = "10.40.1.0/24"
      taille_vm   = "Standard_B2ts_v2"
    }
    test = {
      reseau      = "10.41.0.0/16"
      sous_reseau = "10.41.1.0/24"
      taille_vm   = "Standard_B2ts_v2"
    }
  }
}
