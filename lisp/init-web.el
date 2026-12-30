;; -*- lexical-binding: t -*-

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

(provide 'init-web)
