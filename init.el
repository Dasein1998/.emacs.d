;; -*- lexical-binding: t -*-

(add-to-list 'load-path (expand-file-name "lisp" user-emacs-directory))

(require 'init-core)
(require 'init-package)
(require 'init-magit)

(require 'init-lazy)
(require 'init-env)
(require 'init-vertico)
(require 'init-fonts)
(require 'init-buildin)
(require 'init-key)
(require 'init-web)
(require 'init-org-path)
(require 'init-consult)
(require 'init-note)

;; 初始化完成后恢复 GC 阈值和文件处理器
(add-hook 'after-init-hook
          (lambda ()
            (setq gc-cons-threshold (* 64 1024 1024))  ;; 64MB，比原始默认大很多
            (setq file-name-handler-alist my/init-file-name-handler-alist))
          90)  ;; 低优先级，确保在其他 hook 之后运行

(provide 'init)
