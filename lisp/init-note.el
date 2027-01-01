;; -*- lexical-binding: t -*-


(provide 'init-note)

(setq org-src-fontify-natively nil)
(defadvice org-open-at-point (after my-org-open-at-point activate)
  (while (>  (count-windows) 2)
    (delete-window (cadr (window-list-1)))))

(when (let ((load-prefer-newer t))
        (require 'quick-note-workflow nil t))
  (setq quick-note-stock-journal-file "~/org-roam/1d1t.txt")
  (global-set-key (kbd "C-c n") #'quick-note-workflow-map)
  (global-set-key (kbd "C-c s") #'my/note-semantic-find)
  (global-set-key (kbd "C-c b") #'my/note-reference-backlinks)
  (use-package org-transclusion
    :ensure nil
    :commands (org-transclusion-mode org-transclusion-add org-transclusion-refresh)))

(use-package quick-note
  :init (slot/vc-install :fetcher "github" :repo "Dasein1998/quick-note")
  :custom
  (quick-note-file "~/org-roam/0v.txt")
  ;; 时间戳单独占一行，正文从下一行开始。
  (quick-note-prefix-format "%Y%m%dT%H%M%S")
  :bind ("C-c n n" . quick-note))

(add-hook 'text-mode-hook
  (lambda ()
    (when (string-match "todo.txt" (buffer-name))
      ;; 关键步骤 1: 允许这个 buffer 支持多行语法高亮
      (setq-local font-lock-multiline t)
      (font-lock-add-keywords nil
        '(
          ;; 1. 处理已完成的任务及其下方的解释行
          ;; 使用 [[:space:]] 代替空格更稳健，\\(?:\n +.*\\)* 表示匹配后续所有缩进行
          ("^x .*\\(?:\n +.*\\)*" . 'shadow)
          ;; 2. 处理未完成的任务行（排除以 x 或空格开头的行）
          ("^[^x ].*" . 'font-lock-keyword-face)
          )
        t)
      (font-lock-flush)
      (local-set-key (kbd "C-c c") 'my/todo-mark-done)
      )))

(defun my/todo-mark-done ()
  "将当前行或选中区域内的行标记为完成（todo.txt 格式）。
仅当行首自带创建时间（YYYY-MM-DD）时才添加完成时间，否则只添加 \"x \" 前缀。
已完成的行保持不变。"
  (interactive)
  (let ((date (format-time-string "%Y-%m-%d"))
        (start (if (use-region-p) (region-beginning) (point)))
        (end (if (use-region-p) (region-end) (point))))
    (let ((start-line (line-number-at-pos start))
          (end-line (line-number-at-pos end)))
      (save-excursion
        (goto-char (point-min))
        (forward-line (1- start-line))
        (dotimes (_ (1+ (- end-line start-line)))
          (beginning-of-line)
          (unless (looking-at "x ")
            (if (looking-at "[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\} ")
                ;; 行首有创建时间，添加完成时间：x 完成日期 创建日期 任务
                (insert (concat "x " date " "))
              ;; 行首无创建时间，只添加 x 前缀
              (insert "x ")))
          (forward-line 1))))
    (when (use-region-p)
      (deactivate-mark))))

(use-package org
  :ensure nil
  :config
  (setq org-modules nil)
  (require 'org-tempo)
  (require 'org-protocol)
  ;; (setq org-src-fontify-natively t);;org内代码自动高亮
  (setq word-wrap-by-category t) ;;分词折行
  (setq font-lock-maximum-decoration 1)
(setq org-descriptive-links nil)
(setq org-fontify-whole-heading-line nil)
(setq org-src-fontify-natively nil)
  (require 'org-indent)
  ;;(setq org-startup-indented t)
  (setq org-yank-image-save-method "assets/");;orgmode中，yank media的保存位置
  :bind
  ("C-i" . cape-elisp-block)
  )
(add-hook 'org-mode-hook (lambda () (setq truncate-lines nil))) ;;自动折行
(setq org-blank-before-new-entry '((heading . nil)
				   (plain-list-item . auto)) ;;取消新行前的空白
      )

(setq org-fontify-todo-headline nil)
(setq org-fontify-done-headline nil)
(defadvice org-schedule (after refresh-agenda activate)
  "Refresh org-agenda."
  (org-agenda-refresh))
;; Log time a task was set to DONE.
(setq org-log-done (quote time))

;; Don't log the time a task was rescheduled or redeadlined.
(setq org-log-redeadline nil)
(setq org-log-reschedule nil)
(setq org-read-date-prefer-future 'time)
;; use refile to help archive note just in one file
(setq org-refile-files
      '("~/org-roam/note.org_archive"))
(setq org-refile-targets
      '((nil :maxlevel . 1)
        (org-refile-files :maxlevel . 1)))

(custom-set-faces
  '(org-level-1 ((t (:inherit outline-1 :height 1.1))))
  '(org-level-2 ((t (:inherit outline-2 :height 1.08))))
  '(org-level-3 ((t (:inherit outline-3 :height 1.06))))
  '(org-level-4 ((t (:inherit outline-4 :height 1.04))))
  '(org-level-5 ((t (:inherit outline-5 :height 1.02))))
  '(org-level-6 ((t (:inherit outline-6 :height 1.00))))
) ;;heading的字体大小
;; [[file:...]] 链接的打开方式，按顺序匹配，第一个命中者生效。
;; 网页交给浏览器；org/txt/py/el 等 Emacs 认识的文件仍用 Emacs 打开；
;; 其余（pdf/docx/xlsx/图片/视频/压缩包…）一律交给系统默认程序，
;; 避免在 Emacs 里打开一堆二进制。
(setq org-file-apps
      '(("\\.x?html?\\'" . default)
        (auto-mode . emacs)
        ("\\.*\\'" . default)))

(global-set-key (kbd "C-c i") 'my/org-insert-image-from-clipboard)

;;emacs中文会导致orgmode无法正常高亮。需要添加相应的空格。
(font-lock-add-keywords 'org-mode
                        '(("\\cc\\( \\)[/+*_=~][^a-zA-Z0-9/+*_=~\n]+?[/+*_=~]\\( \\)?\\cc?"
                           (1 (prog1 () (compose-region (match-beginning 1) (match-end 1) ""))))
                          ("\\cc?\\( \\)?[/+*_=~][^a-zA-Z0-9/+*_=~\n]+?[/+*_=~]\\( \\)\\cc"
                           (2 (prog1 () (compose-region (match-beginning 2) (match-end 2) "")))))
                        'append)
(with-eval-after-load 'ox
  (defun eli-strip-ws-maybe (text _backend _info)
    (let* ((text (replace-regexp-in-string
                  "\\(\\cc\\) *\n *\\(\\cc\\)"
                  "\\1\\2" text));; remove whitespace from line break
           ;; remove whitespace from `org-emphasis-alist'
           (text (replace-regexp-in-string "\\(\\cc\\) \\(.*?\\) \\(\\cc\\)"
                                           "\\1\\2\\3" text))
           ;; restore whitespace between English words and Chinese words
           (text (replace-regexp-in-string "\\(\\cc\\)\\(\\(?:<[^>]+>\\)?[a-z0-9A-Z-]+\\(?:<[^>]+>\\)?\\)\\(\\cc\\)"
                                           "\\1 \\2 \\3" text)))
      text))
  (add-to-list 'org-export-filter-paragraph-functions #'eli-strip-ws-maybe))
(use-package writeroom-mode
  :bind ("<f6>" . writeroom-mode)
)

;;;从windows剪贴板插入图片
(defun my/org-insert-image-from-clipboard ()
  "Insert an image from the clipboard into the current org buffer."
  (interactive)
  (let* ((current-dir (file-name-directory buffer-file-name))
	 (file-name-base (file-name-base buffer-file-name))
	 ;;(attach-dir (concat current-dir "assets/" file-name-base "/"))
	 (attach-dir "assets/")
	 (attach-dir-pic "./assets/")
	 (image-file (concat attach-dir (format-time-string "%Y%m%d%H%M%S") ".png"))
	 (image-file-pic (concat attach-dir-pic (format-time-string "%Y%m%d%H%M%S") ".png")));;相对路径
    ;; Ensure attach directory exists
    (unless (file-exists-p attach-dir)
      (make-directory attach-dir t))
    ;; Save the clipboard image to the attach directory
    (if (eq system-type 'windows-nt)
	(shell-command (concat "powershell -command \"Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.Clipboard]::GetImage().Save('" image-file "', [System.Drawing.Imaging.ImageFormat]::Png)\""))
      (error "Unsupported OS")
      )
    ;; Insert the link to the image in the org file
    (insert (concat "[[file:" image-file-pic "]]"));;相对路径
    ;;(org-display-inline-images)
    )
  )
