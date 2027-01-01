;; -*- lexical-binding: t -*-

(defun my/neomacs-egfx-func-arity (original function)
  "Report the EGFX ABI 3 surface signature if Neomacs cannot inspect it."
  (condition-case err
      (funcall original function)
    (invalid-function
     (if (and (eq function 'egfx--native-surface-configure)
              (fboundp 'egfx--native-version)
              (eql (egfx--native-version) 3))
         '(17 . 35)
       (signal (car err) (cdr err))))))

(when (and (eq system-type 'windows-nt)
           (string-equal (downcase (file-name-base invocation-name)) "neomacs"))
  ;; Avoid the EGAF toolbar and the built-in new-tab UI on Windows Neomacs.
  (setq egfx-browser-chrome-engine 'text
        egfx-browser-home-url "about:blank"
        egfx-browser-prewarm-new-tab nil
        egfx-browser-restore-session-on-startup nil)
  (with-eval-after-load 'egfx
    (advice-add 'func-arity :around #'my/neomacs-egfx-func-arity)))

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

(defun my/telega-enable-proxy ()
  "Connect Telega through the local Clash SOCKS5 listener."
  (interactive)
  (telega--addProxy
   '(:@type "proxy" :server "127.0.0.1" :port 7891
     :type (:@type "proxyTypeSocks5"))
   :enable-p t :callback #'ignore))

(defun my/telega ()
  "Start Telega with the local Windows server."
  (interactive)
  (unless (and (boundp 'telega-server-command)
               (file-executable-p telega-server-command))
    (user-error "Telega's Windows server is missing from var/telega/"))
  (let ((native-comp-enable-subr-trampolines nil))
    (require 'telega))
  (call-interactively #'telega))

(when (file-exists-p (expand-file-name "var/telega/telega-server.exe" user-emacs-directory))
  (add-to-list 'load-path (expand-file-name "var/telega/src" user-emacs-directory))
  (setq telega-server-command (expand-file-name "var/telega/telega-server.exe" user-emacs-directory)
        telega-directory (expand-file-name "var/telega/data" user-emacs-directory))
  (autoload 'telega "telega" nil t)
  (add-hook 'telega-before-auth-hook #'my/telega-enable-proxy)
  (let ((potplayer-directory (expand-file-name "~/scoop/apps/potplayer/current/")))
    (when (file-executable-p (expand-file-name "PotPlayerMini64.exe" potplayer-directory))
      (add-to-list 'exec-path potplayer-directory)
      (setq telega-video-player-command "PotPlayerMini64.exe"
            telega-video-play-incrementally t))))

(global-set-key (kbd "C-c T") #'my/telega)

(provide 'init-web)
