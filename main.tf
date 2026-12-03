# Une machine virtuelle Linux sur Azure, avec son réseau.
# À détruire à la fin de la séance : terraform destroy
# Chaque objet Azure a sa fiche dans l'annexe de la semaine 12.

terraform {
  required_version = ">= 1.5"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

# Le bloc provider règle le fournisseur azurerm (Azure Resource Manager, d'où le préfixe ARM_).
# required_providers dit quel fournisseur télécharger ; provider "azurerm" dit comment l'utiliser.
# L'abonnement (subscription) vient de la variable d'environnement ARM_SUBSCRIPTION_ID (voir az login)
provider "azurerm" {
  # Bloc obligatoire, même vide : il règle quelques comportements (par exemple, refuser de supprimer un groupe qui contient des objets créés à la main)
  features {}
}

# Valeurs locales : calculées une fois, réutilisées partout avec local.<nom>
locals {
  # Trusted SSH CIDRs configured by the operator.
  # concat réunit deux listes ; compact retire la valeur vide ; [valeur] : une liste d'un seul élément
  sources_ssh = compact(concat(var.plages_ssh, [var.adresse_source_ssh]))

  # Début commun des noms, par exemple labo-dev

  # Étiquettes posées sur chaque ressource, pour retrouver ce qui vous appartient
  etiquettes = {
    cours    = "420-5R3"
    gere_par = "terraform"
  }
}

# Le groupe de ressources : le dossier qui contient tout le projet
resource "azurerm_resource_group" "labo" {
  for_each = var.environnements
  # Nom vu dans Azure (labo-dev-rg), différent du nom local labo, connu de Terraform seulement
  name = "${var.prefixe}-${each.key}-rg"
  # Région où les ressources sont créées
  location = var.region
  # Étiquettes (tags) de la ressource
  tags = merge(local.etiquettes, { environnement = each.key })
}

# Le réseau virtuel : votre réseau privé dans Azure
resource "azurerm_virtual_network" "labo" {
  for_each = var.environnements
  name     = "${var.prefixe}-${each.key}-vnet"
  # Plage d'adresses du réseau ; elle doit contenir celles des sous-réseaux
  address_space = [each.value.reseau]
  # Même région que le groupe : cette référence crée aussi une dépendance
  location = azurerm_resource_group.labo[each.key].location
  # Groupe qui contient le réseau
  resource_group_name = azurerm_resource_group.labo[each.key].name
  tags                = merge(local.etiquettes, { environnement = each.key })
}

# Le sous-réseau : une tranche d'adresses du réseau, où se branchent les cartes réseau
resource "azurerm_subnet" "interne" {
  for_each            = var.environnements
  name                = "interne"
  resource_group_name = azurerm_resource_group.labo[each.key].name
  # Réseau virtuel qui contient ce sous-réseau
  virtual_network_name = azurerm_virtual_network.labo[each.key].name
  # Plage du sous-réseau (Azure réserve cinq adresses, .0 à .3 et la dernière : la première machine reçoit .4)
  address_prefixes = [each.value.sous_reseau]
}

# L'adresse IP publique : ce qui rend la machine joignable depuis Internet
resource "azurerm_public_ip" "web" {
  for_each            = var.environnements
  name                = "${var.prefixe}-${each.key}-ip"
  location            = azurerm_resource_group.labo[each.key].location
  resource_group_name = azurerm_resource_group.labo[each.key].name
  # Static : l'adresse est fixée à la création et ne change plus jusqu'à la destruction
  allocation_method = "Static"
  # sku : la gamme de l'adresse ; Standard est celle du cours
  sku  = "Standard"
  tags = merge(local.etiquettes, { environnement = each.key })
}

# Le groupe de sécurité (NSG) : la liste des connexions permises
resource "azurerm_network_security_group" "web" {
  for_each            = var.environnements
  name                = "${var.prefixe}-${each.key}-nsg"
  location            = azurerm_resource_group.labo[each.key].location
  resource_group_name = azurerm_resource_group.labo[each.key].name
  tags                = merge(local.etiquettes, { environnement = each.key })

  # No public SSH allow rule unless trusted CIDRs are explicitly configured. Azure default rules still apply.
  # security_rule { } est un bloc imbriqué : pas de signe =, il regroupe des arguments dans la ressource.
  dynamic "security_rule" {
    for_each = length(local.sources_ssh) > 0 ? [1] : []
    content {
    name = "ssh-depuis-mon-poste"
    # Ordre d'examen : le plus petit nombre passe en premier (100 à 4096)
    priority = 100
    # Inbound : vers la machine ; Outbound : depuis la machine
    direction = "Inbound"
    # Allow (permettre) ou Deny (refuser)
    access   = "Allow"
    protocol = "Tcp"
    # Port de départ chez le client : n'importe lequel
    source_port_range = "*"
    # Port visé sur la machine : 22, SSH
    destination_port_range = "22"
    # Trusted sources supplied by the operator.
    source_address_prefixes = local.sources_ssh
    # Vers quelle adresse : toutes celles protégées par ce groupe
    destination_address_prefix = "*"
    }
  }
}

# La carte réseau : elle branche la machine dans le sous-réseau
resource "azurerm_network_interface" "web" {
  for_each            = var.environnements
  name                = "${var.prefixe}-${each.key}-nic"
  location            = azurerm_resource_group.labo[each.key].location
  resource_group_name = azurerm_resource_group.labo[each.key].name
  tags                = merge(local.etiquettes, { environnement = each.key })

  # Configuration IP de la carte (bloc obligatoire)
  ip_configuration {
    name = "interne"
    # Sous-réseau où la carte se branche (.id : l'identifiant Azure de la ressource)
    subnet_id = azurerm_subnet.interne[each.key].id
    # Dynamic : Azure choisit la première adresse libre du sous-réseau
    private_ip_address_allocation = "Dynamic"
    # L'adresse publique portée par cette carte
    public_ip_address_id = azurerm_public_ip.web[each.key].id
  }
}

# Associe le groupe de sécurité au sous-réseau : il protège toutes les machines du sous-réseau.
# Sans association, il ne protège rien. On l'associe au sous-réseau plutôt qu'à chaque carte réseau.
resource "azurerm_subnet_network_security_group_association" "interne" {
  for_each                  = var.environnements
  subnet_id                 = azurerm_subnet.interne[each.key].id
  network_security_group_id = azurerm_network_security_group.web[each.key].id
}

# La machine virtuelle Linux
resource "azurerm_linux_virtual_machine" "web" {
  for_each            = var.environnements
  name                = "${var.prefixe}-${each.key}-vm"
  location            = azurerm_resource_group.labo[each.key].location
  resource_group_name = azurerm_resource_group.labo[each.key].name
  # Taille : processeur et mémoire (Standard_B1s : 1 processeur, 1 Go)
  size = each.value.taille_vm
  # Compte créé sur la machine (Azure refuse admin et root)
  admin_username = var.utilisateur_admin
  # Cartes réseau de la machine ; la première est la principale
  network_interface_ids = [azurerm_network_interface.web[each.key].id]
  # Connexion par clé seulement, aucun mot de passe
  disable_password_authentication = true
  tags                            = merge(local.etiquettes, { environnement = each.key })

  # La clé publique déposée sur la machine ; file() lit le fichier sur vm1
  admin_ssh_key {
    username   = var.utilisateur_admin
    public_key = file(pathexpand(var.chemin_cle_publique))
  }

  # Le disque système, créé et détruit avec la machine
  os_disk {
    # Mise en cache des lectures et écritures du disque
    caching = "ReadWrite"
    # Type de disque : Standard_LRS est le moins cher
    storage_account_type = "Standard_LRS"
  }

  # L'image de départ : Ubuntu 24.04, dernière version publiée par Canonical
  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}
