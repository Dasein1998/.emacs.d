;; -*- lexical-binding: t -*-

(require 'hydra)

(defvar my/org-hydra-prefix-map (make-sparse-keymap))

(defhydra my/org-hydra (my/org-hydra-prefix-map "" :color pink :hint nil)
  ("k" org-previous-visible-heading "Back")
  ("j" org-next-visible-heading "Forward")
  ("h" org-do-promote "Promote or demote current heading")
  ("l" org-do-demote "Demote current heading")
  ("c" nil)
  ("s" consult-line "conSult-line")
  ("L" org-super-links-link "Link org tree")
  ("d" org-super-links-delete-link "Delete link")
  ("a" org-archive-subtree "Archive org subtree")
  ("w" widen "Widen buffer")
  ("i" org-narrow-to-subtree "go Into narrow buffer to current subtree")
  ("H" org-toggle-heading "plain list transfer Headline")
  ("r" org-refile "Refile entry to a different location")
  ("u" undo "undo")
  ("G" end-of-buffer "Go to end of buffer"))

(provide 'init-org-hydra)
