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
;; https://emacs-china.org/t/emacs-utf-8/21143/28?u=dasein

(if (display-graphic-p) ;; GUI mode
       (progn (tool-bar-mode -1)                           ;; 关闭工具栏，tool-bar-mode 即为一个 Minor Mode
           (menu-bar-mode -1))                        ;; 关闭菜单栏
    ;; Terminal mode
    (progn (menu-bar-mode 1)
    (tool-bar-mode 1)))
(fset 'yes-or-no-p 'y-or-n-p)                ; yes or no 改为 y or n
;(setq confirm-kill-emacs #'yes-or-no-p)     ; 在关闭 Emacs 前询问是否确认关闭，防止误触
(electric-pair-mode t)                       ; 自动补全括号
(add-hook 'prog-mode-hook #'show-paren-mode) ; 编程模式下，光标在括号上时高亮另一个括号
(column-number-mode t)                       ; 在 Mode line 上显示列号
(global-auto-revert-mode t)                  ; 当另一程序修改了文件时，让 Emacs 及时刷新 Buffer
(delete-selection-mode t)                    ; 选中文本后输入文本会替换文本（更符合我们习惯了的其它编辑器的逻辑）
(setq make-backup-files nil)                 ; 关闭文件自动备份
(add-hook 'prog-mode-hook #'hs-minor-mode)   ; 编程模式下，可以折叠代码块
;; (global-display-line-numbers-mode 1)         ; 在 Window 显示行号
; (savehist-mode 1)                            ; （可选）打开 Buffer 历史记录保存
;(setq display-line-numbers-type 'relative)  ; （可选）显示相对行号
(setq-default cursor-type 'bar)              ;设置光标为竖线
(setq inhibit-splash-screen t)               ;关闭首页
(setq visible-bell t)                        ;避免Emacs在出错时发出声音
(setq mouse-yank-at-point t)
(blink-cursor-mode 0)                        ;避免光标闪烁
;(setq split-width-threshold 1)              ;强制左右分屏
;当大于两个buffer时，删除前一个。
;; (setq jit-lock-defer-timer 0.1)
(setq org-src-fontify-natively nil)
(defadvice org-open-at-point (after my-org-open-at-point activate)
  (while (>  (count-windows) 2)
    (delete-window (cadr (window-list-1)))))

(setq backup-directory-alist
      `(("." . ,(concat user-emacs-directory "backups"))));autosave in one dir

(setq custom-file (expand-file-name "custom.el" user-emacs-directory))
;; (setopt custom-file "~/.emacs.d/custom.el")
;; (load custom-file t)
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
      ;; use-package-always-defer t            ;避免每个软件包都需要加 ":defer t"
      use-package-expand-minimally t
      use-package-ensure-function #'my/use-package-ensure)

(add-to-list 'load-path (expand-file-name "lisp" user-emacs-directory))
(set-frame-parameter (selected-frame) 'buffer-predicate
		     (lambda (buf) (not (string-match-p "^*" (buffer-name buf)))));;only cycle through buffers whose name does not start with an *
(setq frame-title-format
      '((:eval (if (buffer-file-name)
                   (abbreviate-file-name (buffer-file-name))
                 "%b"))))


(cl-defun slot/vc-install (&key (fetcher "github") repo name rev backend)
  (let* ((url (format "https://%s.com/%s" fetcher repo))
         (iname (when name (intern name)))
         (pac-name (or iname (intern (file-name-base repo)))))
    (unless (package-installed-p pac-name)
      (package-vc-install url iname rev backend))))


;; 核心模块 — 立即加载
(require 'init-lazy)
(require 'init-env)
(require 'init-vertico)       ;; 补全框架，需要尽早就位
(require 'init-fonts)         ;; 字体设置，需要在 GUI 出现前执行
(require 'init-buildin)
(require 'init-key)
(use-package egfx-browser
  :ensure nil
  :bind ("C-c W" . egfx-browser-open)
  :commands egfx-browser-doctor
  :init
  (setq egfx-browser-profile-directory
        (expand-file-name "var/egfx-browser/profile/" user-emacs-directory)))

(defun my/telegram ()
  "在 Emacs 内打开 Telegram Web。"
  (interactive)
  (egfx-browser-open "https://web.telegram.org/k/"))

(when (file-exists-p (expand-file-name "var/telega/telega-server.exe" user-emacs-directory))
  (add-to-list 'load-path (expand-file-name "var/telega/src" user-emacs-directory))
  (setq telega-server-command (expand-file-name "var/telega/telega-server.exe" user-emacs-directory)
        telega-directory (expand-file-name "var/telega/data" user-emacs-directory))
  (defun my/telega-enable-proxy ()
    "通过本机 Clash 连接 Telegram。"
    (interactive)
    (telega--addProxy
        '(:server "127.0.0.1" :port 7890 :type (:@type "proxyTypeSocks5"))
      :enable-p t :callback #'ignore))
  (add-hook 'telega-before-auth-hook #'my/telega-enable-proxy)
  (let ((potplayer-directory (expand-file-name "~/scoop/apps/potplayer/current/")))
    (when (file-executable-p (expand-file-name "PotPlayerMini64.exe" potplayer-directory))
      (add-to-list 'exec-path potplayer-directory)
      (setq telega-video-player-command "PotPlayerMini64.exe"
            telega-video-play-incrementally t)))
  (defun my/telega ()
    "启动 Windows 原生 Telegram 客户端。"
    (interactive)
    (let ((native-comp-enable-subr-trampolines nil))
      (require 'telega))
    (call-interactively #'telega))
  (global-set-key (kbd "C-c T") #'my/telega))

(require 'init-org-path)      ;; 很轻：不加载 org，只注册一个 org-mode-hook
(when (let ((load-prefer-newer t))
        (require 'quick-note-workflow nil t))
  (setq quick-note-stock-journal-file "~/org-roam/1d1t.txt")
  (global-set-key (kbd "C-c n") #'quick-note-workflow-map)
  (global-set-key (kbd "C-c s") #'my/note-semantic-find)
  (global-set-key (kbd "C-c b") #'my/note-reference-backlinks)
  (use-package org-transclusion
    :commands (org-transclusion-mode org-transclusion-add org-transclusion-refresh)))
(require 'init-consult)
(require 'init-note)
(autoload 'my/codex "init-codex" nil t)
(global-set-key (kbd "C-c Q") #'my/codex)
(autoload 'next-action-capture "next-action" nil t)
(autoload 'next-action-open "next-action" nil t)
(global-set-key (kbd "C-c j") #'next-action-capture)
(global-set-key (kbd "C-c J") #'next-action-open)
(require 'init-buildin)

;; 初始化完成后恢复 GC 阈值和文件处理器
(add-hook 'after-init-hook
          (lambda ()
            (setq gc-cons-threshold (* 64 1024 1024))  ;; 64MB，比原始默认大很多
            (setq file-name-handler-alist my/init-file-name-handler-alist))
          90)  ;; 低优先级，确保在其他 hook 之后运行

(provide 'init)
