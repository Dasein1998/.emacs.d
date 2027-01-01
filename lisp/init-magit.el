;; -*- lexical-binding: t -*-

(use-package magit
  :ensure nil
  :commands magit-status)

(with-eval-after-load 'package-vc
  (unless (assq 'magit package-vc-selected-packages)
    (add-to-list 'package-vc-selected-packages
                 '(magit :url "https://github.com/roife/magit"
                         :branch "main" :lisp-dir "lisp"))))

(provide 'init-magit)
