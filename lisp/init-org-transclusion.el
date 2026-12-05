;;; init-org-transclusion.el --- Embed timestamped notes in Org -*- lexical-binding: t -*-

(require 'init-note-reference)

(defun my/org-transclusion--quick-note (link _properties)
  "Return the source range for a quicknote LINK."
  (when (equal (org-element-property :type link) "quicknote")
    (let ((timestamp (org-element-property :path link))
          (file (my/note-reference--source)))
      (unless (and (string-match-p
                    (concat "\\`" my/note-reference--timestamp "\\'") timestamp)
                   (or (get-file-buffer file) (file-readable-p file)))
        (user-error "无效的笔记引用或找不到笔记文件"))
      (with-current-buffer (find-file-noselect file)
        (save-excursion
          (save-restriction
            (widen)
            (goto-char (point-min))
            (let ((case-fold-search nil))
              (unless (re-search-forward
                       (concat "^" (regexp-quote timestamp) my/note-reference--header-end)
                       nil t)
                (user-error "找不到笔记 %s" timestamp))
              (let ((beg (line-beginning-position))
                    (end (if (re-search-forward my/note-reference--header nil t)
                             (match-beginning 0)
                           (point-max))))
                (goto-char end)
                (skip-chars-backward " \t\r\n" beg)
                (forward-line 1)
                (setq end (point))
                (list :tc-type "others-default"
                      :src-buf (current-buffer)
                      :src-beg beg
                      :src-end end
                      :src-content (buffer-substring-no-properties beg end))))))))))

(with-eval-after-load 'ol
  (org-link-set-parameters
   "quicknote" :follow (lambda (timestamp _argument)
                         (my/note-reference--visit timestamp))))

(use-package org-transclusion
  :ensure t
  :commands (org-transclusion-mode org-transclusion-add org-transclusion-refresh)
  :config
  (add-hook 'org-transclusion-add-functions #'my/org-transclusion--quick-note))

(defun my/org-transclusion-insert-note ()
  "Select a quick note and expand its text at point in an Org buffer."
  (interactive)
  (unless (derived-mode-p 'org-mode)
    (user-error "请在 Org 文件中插入笔记正文"))
  (let ((notes (my/note-reference--candidates)))
    (unless notes
      (user-error "未找到带时间戳的笔记"))
    (let* ((choice (completing-read "嵌入笔记正文： " notes nil t))
           (timestamp (cdr (assoc choice notes))))
      (unless (bound-and-true-p org-transclusion-mode)
        (org-transclusion-mode 1))
      (unless (bolp)
        (end-of-line)
        (insert "\n"))
      (insert (format "#+transclude: [[quicknote:%s]]\n" timestamp))
      (forward-line -1)
      (org-transclusion-add))))

(provide 'init-org-transclusion)
