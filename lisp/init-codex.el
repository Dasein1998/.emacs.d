;;; init-codex.el --- Run Codex in an Emacs buffer -*- lexical-binding: t; -*-

(require 'project)
(require 'subr-x)

(defun my/codex (prompt)
  "Run Codex with PROMPT in the current project's root."
  (interactive (list (read-string "Codex 任务: ")))
  (when (string-empty-p (string-trim prompt))
    (user-error "请输入 Codex 任务"))
  (let* ((directory (or (when-let* ((project (project-current)))
                          (project-root project))
                        default-directory))
         (default-directory directory)
         (command (or (executable-find "codex")
                      (let ((installed (expand-file-name
                                        "Programs/OpenAI/Codex/bin/codex.exe"
                                        (getenv "LOCALAPPDATA"))))
                        (and (file-executable-p installed) installed))
                      (user-error "找不到 Codex CLI")))
         (buffer (generate-new-buffer "*Codex*")))
    (with-current-buffer buffer
      (setq default-directory directory)
      (insert "工作目录 " directory "\n\n" prompt "\n\n")
      (special-mode))
    (let ((process
           (make-process
            :name "codex" :buffer buffer :connection-type 'pipe
            :coding 'utf-8-unix :command (list command "exec" "--color" "never" "-"))))
      (process-send-string process (concat prompt "\n"))
      (process-send-eof process))
    (display-buffer buffer)))

(provide 'init-codex)
