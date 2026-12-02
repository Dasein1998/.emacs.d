;; -*- lexical-binding: t -*-

(provide 'init-env)
(setenv "PATH" (concat (getenv "PATH") ";" "C:\\Program Files\\Git\\usr\\bin"))
(setenv "PATH" (concat (getenv "PATH") ";" "E:\\Program Files\\Git\\usr\\bin"))
;; (setenv "SHELL" (concat (getenv "PATH") ";" "C:\\Windows\\System32\\WindowsPowerShell\\v1.0\\powershell.exe"))
;; 设置 EMACS_PROFILE_STARTUP 后再启动 Emacs，可记录加载耗时。
(when (getenv "EMACS_PROFILE_STARTUP")
  (use-package benchmark-init
    :ensure t
    :config
    (add-hook 'after-init-hook #'benchmark-init/deactivate)))
