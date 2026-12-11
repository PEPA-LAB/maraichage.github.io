# =============================================================================
# Recensement 2026 du maraîchage diversifié (Wallonie, Bruxelles, communes à facilités)
# Objectif : présenter le nombre de fermes par province et les priorités de recherche
#            citées par les maraîcher·ères.
# Source   : Paris A., Agnan Y., Lobet G. (2026). Recensement 2026 du maraîchage
#            diversifié en Wallonie, à Bruxelles et dans les communes à facilités.
#            UCLouvain, ELI. https://doi.org/10.5281/zenodo.24588962
# Script de la fiche (PEPA Lab, 2026-12-11), pas l'analyse originale : les données
#            individuelles des fermes ne sont pas publiques ; le script travaille sur
#            les chiffres agrégés du rapport (../donnees.csv).
# Entrées  : ../donnees.csv
# Sorties  : figure_principale.png
# Packages : readr, dplyr, tidyr, ggplot2, patchwork (testé avec R 4.3)
# =============================================================================

# 0. Packages -----------------------------------------------------------------
suppressPackageStartupMessages({library(readr); library(dplyr); library(tidyr); library(ggplot2); library(patchwork)})

# 1. Import -------------------------------------------------------------------
d <- read_csv("../donnees.csv", show_col_types = FALSE)

# 2. Préparation --------------------------------------------------------------
prov <- d |> filter(tableau %in% c("provinces", "provinces_validees")) |>
  select(tableau, variable, valeur) |>
  pivot_wider(names_from = tableau, values_from = valeur) |>
  mutate(non_validees = provinces - provinces_validees,
         variable = sub(" \\(Brabant flamand\\)", "", variable))
stopifnot(sum(prov$provinces) == 377, sum(prov$provinces_validees) == 201)  # contrôle Tableau 1

prio <- d |> filter(tableau == "priorites_recherche") |>
  mutate(top3 = rank(-valeur, ties.method = "first") <= 3)

# 3. Descriptif ---------------------------------------------------------------
cat("Taux de validation par les maraîcher·ères :", round(100 * 201 / 377), "%\n")
print(prov |> mutate(taux_validation = round(100 * provinces_validees / provinces)))

# 4. Tests --------------------------------------------------------------------
# Aucun : chiffres descriptifs agrégés.

# 5. Figure -------------------------------------------------------------------
p1 <- prov |> pivot_longer(c(provinces_validees, non_validees), names_to = "statut", values_to = "n") |>
  mutate(statut = factor(statut, levels = c("non_validees", "provinces_validees"),
                         labels = c("Recensement manuel", "Validée par la ferme")),
         variable = reorder(variable, n, sum)) |>
  ggplot(aes(x = n, y = variable, fill = statut)) +
  geom_col(width = 0.75) +
  geom_text(data = prov, aes(x = provinces, y = variable, label = provinces), inherit.aes = FALSE,
            hjust = -0.2, size = 4.2) +
  scale_fill_manual(values = c("Validée par la ferme" = "#2a7a4b", "Recensement manuel" = "#b9d3c0"), name = NULL) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.15))) + coord_cartesian(clip = "off") +
  labs(x = "Fermes recensées", y = NULL, title = "377 fermes dans 188 communes") +
  theme_minimal(base_size = 13) +
  theme(legend.position = "bottom", panel.grid.major.y = element_blank(), plot.title = element_text(face = "bold"), plot.title.position = "plot")

p2 <- ggplot(prio, aes(x = valeur, y = reorder(stringr::str_wrap(variable, 28), valeur), fill = top3)) +
  geom_col(width = 0.75) +
  geom_text(aes(label = valeur), hjust = -0.25, size = 4) +
  scale_fill_manual(values = c(`TRUE` = "#e6a817", `FALSE` = "#f3d79a"), guide = "none") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.12))) + coord_cartesian(clip = "off") +
  labs(x = "Répondant·es citant le thème (sur 120)", y = NULL, title = "Priorités de recherche citées") +
  theme_minimal(base_size = 13) +
  theme(panel.grid.major.y = element_blank(), plot.title = element_text(face = "bold"), plot.title.position = "plot")

fig <- p1 + p2 + plot_layout(widths = c(1, 1.1)) +
  plot_annotation(caption = "Recensement 2026 du maraîchage diversifié (Paris, Agnan & Lobet, UCLouvain)")
ggsave("figure_principale.png", fig, width = 10, height = 6.25, dpi = 160, bg = "white")

# 6. Export -------------------------------------------------------------------
# Rien d'autre à exporter : donnees.csv contient déjà tous les chiffres.
