;; -*- lexical-binding: t -*-

(when IS-WINDOWS
  ;; 原生 GnuPG 能识别 package.el 传入的 Windows 密钥环路径。
  (let ((gpg (expand-file-name "~/scoop/apps/gnupg/current/bin/gpg.exe")))
    (when (file-executable-p gpg)
      (setq epg-gpg-program gpg))))

(setq package-archives '(("gnu" . "https://mirrors.ustc.edu.cn/elpa/gnu/")
                         ("melpa" . "https://mirrors.ustc.edu.cn/elpa/melpa/")
                         ("nongnu" . "https://mirrors.ustc.edu.cn/elpa/nongnu/")
                         ("egfx" . "https://emacs-gfx.github.io/packages/")))
(when (< emacs-major-version 27)
  (require 'package)
  (package-initialize))

(defun my/use-package-ensure (name packages state &rest args)
  "Use the package manager only for missing or pinned PACKAGES."
  (let ((pending
         (delq nil
               (mapcar (lambda (package)
                         (unless (and (symbolp package)
                                      (or (null package)
                                          (and (fboundp 'package-installed-p)
                                               (package-installed-p
                                                (if (eq package t)
                                                    (use-package-as-symbol name)
                                                  package)))))
                           package))
                       packages))))
    (when pending
      (apply #'use-package-ensure-elpa name pending state args))))

(setq
      use-package-always-ensure t            ;避免每个软件包都需要加 ":ensure t"
      use-package-expand-minimally t
      use-package-ensure-function #'my/use-package-ensure)

(cl-defun slot/vc-install (&key (fetcher "github") repo name rev backend lisp-dir)
  (let* ((url (format "https://%s.com/%s" fetcher repo))
         (iname (when name (intern name)))
         (pac-name (or iname (intern (file-name-base repo)))))
    (unless (package-installed-p pac-name)
      (package-vc-install
       (if lisp-dir
           (cons pac-name (list :url url :lisp-dir lisp-dir))
         url)
       rev backend iname))))

(provide 'init-package)
