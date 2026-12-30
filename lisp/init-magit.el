;; -*- lexical-binding: t -*-

(use-package magit
  :ensure nil
  :init (slot/vc-install :repo "roife/magit" :rev "main" :lisp-dir "lisp")
  :commands magit-status)

(provide 'init-magit)
