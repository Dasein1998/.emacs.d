;; -*- lexical-binding: t -*-

;; Emacs server —— 配合 emacsclient 实现毫秒级启动
(require 'server)
(unless (or (daemonp) (server-running-p))
  (server-start))

(defconst IS-WINDOWS (eq system-type 'windows-nt))
(defconst IS-LINUX (eq system-type 'gnu/linux))
(when (eq system-type 'windows-nt)
  (setq file-name-coding-system 'gbk))
(when (eq system-type 'darwin) ;; mac specific settings
    (setq mac-option-modifier 'alt)
    (setq mac-command-modifier 'meta)
    (global-set-key [kp-delete] 'delete-char) ;; sets fn-delete to be right-delete
)

(if (display-graphic-p) ;; GUI mode
       (progn (tool-bar-mode -1)                           ;; 关闭工具栏，tool-bar-mode 即为一个 Minor Mode
           (menu-bar-mode -1))                        ;; 关闭菜单栏
    (progn (menu-bar-mode 1)
    (tool-bar-mode 1)))
(fset 'yes-or-no-p 'y-or-n-p)                ; yes or no 改为 y or n
(electric-pair-mode t)                       ; 自动补全括号
(add-hook 'prog-mode-hook #'show-paren-mode) ; 编程模式下，光标在括号上时高亮另一个括号
(column-number-mode t)                       ; 在 Mode line 上显示列号
(global-auto-revert-mode t)                  ; 当另一程序修改了文件时，让 Emacs 及时刷新 Buffer
(delete-selection-mode t)                    ; 选中文本后输入文本会替换文本（更符合我们习惯了的其它编辑器的逻辑）
(setq make-backup-files nil)                 ; 关闭文件自动备份
(add-hook 'prog-mode-hook #'hs-minor-mode)   ; 编程模式下，可以折叠代码块
(setq-default cursor-type 'bar)              ;设置光标为竖线
(setq inhibit-splash-screen t)               ;关闭首页
(setq visible-bell t)                        ;避免Emacs在出错时发出声音
(setq mouse-yank-at-point t)
(blink-cursor-mode 0)                        ;避免光标闪烁

(setq backup-directory-alist
      `(("." . ,(concat user-emacs-directory "backups"))));autosave in one dir

(setq custom-file (expand-file-name "custom.el" user-emacs-directory))
(load custom-file 'noerror 'nomessage)

(set-frame-parameter (selected-frame) 'buffer-predicate
		     (lambda (buf) (not (string-match-p "^*" (buffer-name buf)))));;only cycle through buffers whose name does not start with an *
(setq frame-title-format
      '((:eval (if (buffer-file-name)
                   (abbreviate-file-name (buffer-file-name))
                 "%b"))))

(provide 'init-core)
