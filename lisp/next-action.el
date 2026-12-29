&;;; next-action.el --- Turn a thought into a next action -*- lexical-binding: t; -*-

(require 'org)
(require 'org-capture)
(require 'subr-x)

(defcustom next-action-file
  (expand-file-name "var/next-action/inbox.org" user-emacs-directory)
  "Org file where captured actions are stored."
  :type 'file
  :group 'org)

(defun next-action--source-link ()
  "Return a link to the current file, using a note timestamp when available."
  (when buffer-file-name
    (let ((location
           (or (when (and (bound-and-true-p quick-note-file)
                          (file-equal-p buffer-file-name quick-note-file))
                 (save-excursion
                   (end-of-line)
                   (when (re-search-backward
                          "^\\([0-9]\\{8\\}T[0-9]\\{6\\}\\)\\(?:[ \t]\\|$\\)" nil t)
                     (match-string-no-properties 1))))
               (number-to-string (line-number-at-pos nil t)))))
      (org-link-make-string
       (concat "file:" (org-link-escape buffer-file-name) "::" location)
       (file-name-nondirectory buffer-file-name)))))

;;;###autoload
(defun next-action-capture ()
  "Capture one concrete action, with a link back to the source."
  (interactive)
  (let* ((source (next-action--source-link))
         (excerpt (when (use-region-p)
                    (string-trim
                     (replace-regexp-in-string
                      "[[:space:]]+" " "
                      (buffer-substring-no-properties
                       (region-beginning) (region-end))))))
         (org-capture-templates
          '(("a" "下一步" entry (file next-action-file)
             "* TODO %^{下一步具体做什么}\n  %U\n  %?"
             :prepend t :empty-lines 1 :jump-to-captured nil))))
    (make-directory (file-name-directory next-action-file) t)
    (org-capture nil "a")
    (when (and (derived-mode-p 'org-mode) (bound-and-true-p org-capture-mode))
      (when source (insert "来源 " source "\n  "))
      (when (and excerpt (not (string-empty-p excerpt)))
        (insert "摘录 " excerpt "\n  ")))))

;;;###autoload
(defun next-action-open ()
  "Open the action inbox."
  (interactive)
  (make-directory (file-name-directory next-action-file) t)
  (find-file next-action-file))

(provide 'next-action)
;;; next-action.el ends here
