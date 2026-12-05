;; -*- lexical-binding: t -*-

(provide 'init-key)
;; (global-set-key (kbd "M-f") 'forward-char)
;; (global-set-key (kbd "M-b") 'backward-char)
; (global-unset-key (kbd "M-<"))
; (global-unset-key (kbd "M->"))
; (global-set-key (kbd "M-<") 'undo)
; (global-set-key (kbd "M->") 'undo-redo)

(defun my-init-file()
  (interactive)
  (find-file "~/.emacs.d/lisp/"))
(use-package ace-window
  :ensure t
  :bind
  ("M-o" . ace-window)
  :config
  ;;(global-set-key (kbd "M-o") 'ace-window)
  (setq aw-keys '(?a ?s ?d ?f ?g ?h ?j ?k ?l))
  (defvar aw-dispatch-alist
    '((?x aw-delete-window "Delete Window")
      (?m aw-swap-window "Swap Windows")
      (?M aw-move-window "Move Window")
      (?c aw-copy-window "Copy Window")
      (?j aw-switch-buffer-in-window "Select Buffer")
      (?n aw-flip-window)
      (?u aw-switch-buffer-other-window "Switch Buffer Other Window")
      (?c aw-split-window-fair "Split Fair Window")
      (?v aw-split-window-vert "Split Vert Window")
      (?b aw-split-window-horz "Split Horz Window")
      (?o delete-other-windows "Delete Other Windows")
      (?? aw-show-dispatch-help))
    "List of actions for `aw-dispatch-default'.")
  )
(use-package marginalia
  :ensure t
  :hook
  (on-first-input . marginalia-mode)
  )

(use-package embark
  :ensure t
  :disabled t
  :bind
  (("C-." . embark-act)         ;; pick some comfortable binding
   ("C-;" . embark-dwim)        ;; good alternative: M-.
   ("C-h B" . embark-bindings)) ;; alternative for `describe-bindings'
  :init
  (setq prefix-help-command #'embark-prefix-help-command)
  (add-hook 'eldoc-documentation-functions #'embark-eldoc-first-target)
  :config
  (add-to-list 'display-buffer-alist
               '("\\`\\*Embark Collect \\(Live\\|Completions\\)\\*"
                 nil
                 (window-parameters (mode-line-format . none))))
  (setq embark-minimal-indicator nil)
                 )


(use-package embark-consult
  :ensure t ; only need to install it, embark loads it after consult if found
  :hook
  (embark-collect-mode . consult-preview-at-point-mode))

(use-package mwim
  :bind
  ("C-a" . mwim-beginning-of-code-or-line)
  ("C-e" . mwim-end-of-code-or-line))

(use-package which-key
  :hook
  (on-first-input . which-key-mode)
  )

(use-package hydra
  :defer t)

(use-package init-org-hydra
  :ensure nil
  :bind-keymap ("C-c o" . my/org-hydra-prefix-map))

(use-package expand-region
  :bind ("C-=" . er/expand-region))

(use-package newcomment
  :ensure nil
  :bind ([remap comment-dwim] . #'comment-or-uncomment)
  :config
  (defun comment-or-uncomment ()
    (interactive)
    (if (region-active-p)
        (comment-or-uncomment-region (region-beginning) (region-end))
      (if (save-excursion
            (beginning-of-line)
            (looking-at "\\s-*$"))
          (call-interactively 'comment-dwim)
        (comment-or-uncomment-region (line-beginning-position) (line-end-position)))))
  :custom
  (comment-auto-fill-only-comments t)
  )

(use-package helpful
  :ensure t
  :bind
  ("C-h f" . helpful-callable)
  ("C-h v" . helpful-variable)
  ("C-h k" . helpful-key)
  ("C-h x" . helpful-command)
  ("C-c C-d" . helpful-at-point)
  ("C-h F" . helpful-function)
  )

(setq mouse-wheel-scroll-amount '(2 ((shift) . 1) ((control) . nil)))
(setq scroll-conservatively most-positive-fixnum)
(setq scroll-preserve-screen-position t)
(setq fast-but-imprecise-scrolling nil)
(setq mouse-wheel-progressive-speed nil) ;;禁止emacs滚动加速

;; 笔记命令前缀。现有 C-c s、C-c b 和 Org-transclusion 正文键位仍可使用。
(define-prefix-command 'my/note-command-map)
(global-set-key (kbd "C-c n") #'my/note-command-map)
(define-key my/note-command-map (kbd "n") #'quick-note)
(define-key my/note-command-map (kbd "i") #'my/note-reference-insert)
(define-key my/note-command-map (kbd "b") #'my/note-reference-backlinks)
(define-key my/note-command-map (kbd "s") #'my/note-semantic-find)
(define-key my/note-command-map (kbd "u") #'my/note-semantic-update-index)
(define-key my/note-command-map (kbd "k") #'my/note-semantic-save-api-key)
(define-key my/note-command-map (kbd "r") #'my/note-reference-random-grid)
(define-key my/note-command-map (kbd "g") #'my/note-semantic-grid)
(define-key my/note-command-map (kbd "t") #'my/org-transclusion-insert-note)
(define-key my/note-command-map (kbd "a") #'org-transclusion-add)
(define-key my/note-command-map (kbd "m") #'org-transclusion-mode)

(use-package tempel
  :ensure t
  ;; 绑定快捷键用于手动触发表段或跳转
  :bind (("M-+" . tempel-complete) ;; 触发补全
         ("M-*" . tempel-insert)   ;; 直接选择插入
         :map tempel-map
         ("M-n" . tempel-next)     ;; 模板内下一个场
         ("M-p" . tempel-previous)) ;; 模板内上一个场

  :init
  ;; 将 Tempel 挂载到补全列表
  (defun tempel-setup-capf ()
    (setq-local completion-at-point-functions
                (cons #'tempel-expand
                      completion-at-point-functions)))

  (add-hook 'conf-mode-hook 'tempel-setup-capf)
  (add-hook 'prog-mode-hook 'tempel-setup-capf)
  (add-hook 'text-mode-hook 'tempel-setup-capf))
