;;; init-note-reference.el --- Link to timestamped quick notes -*- lexical-binding: t -*-

(require 'button)
(require 'cl-lib)
(require 'rx)
(require 'subr-x)

(defconst my/note-reference--timestamp
  (rx (= 8 digit) "T" (= 6 digit)))

(defconst my/note-reference--header-end
  "\\(?:[ \t]+\\|\r?$\\)"
  "Suffix after a timestamp, grouped so it cannot match on its own.")

(defconst my/note-reference--header
  (concat "^\\(" my/note-reference--timestamp "\\)"
          my/note-reference--header-end))

(defconst my/note-reference--link
  (concat "((\\(" my/note-reference--timestamp "\\)))"))

(defun my/note-reference--source ()
  "Return the current quick-note file."
  (expand-file-name
   (or (bound-and-true-p quick-note-file) "~/org-roam/0v.txt")))

(defun my/note-reference--notes ()
  "Collect (TEXT . TIMESTAMP) pairs from the quick-note file."
  (with-current-buffer (find-file-noselect (my/note-reference--source))
    (save-excursion
      (save-restriction
        (widen)
        (goto-char (point-max))
        (let ((end (point)) candidates)
          (while (re-search-backward my/note-reference--header nil t)
            (let ((timestamp (match-string-no-properties 1))
                  (start (match-beginning 0)))
              (push (cons (string-trim-right
                           (buffer-substring-no-properties start end))
                          timestamp)
                    candidates)
              (setq end start)))
          candidates)))))

(defun my/note-reference--candidates ()
  "Collect timestamped notes with single-line labels for completion."
  (mapcar (lambda (note)
            (cons (string-trim
                   (replace-regexp-in-string "[[:space:]\n\r]+" " " (car note)))
                  (cdr note)))
          (my/note-reference--notes)))

(defun my/note-reference--ranges ()
  "Return the editable bounds of each note in the widened source buffer."
  (save-excursion
    (goto-char (point-max))
    (let ((end (point)) ranges)
      (while (re-search-backward my/note-reference--header nil t)
        (let ((start (point))
              (header-end (match-end 0)))
          (push (cons start (save-excursion
                              (goto-char end)
                              (skip-chars-backward "\r\n" header-end)
                              (point)))
                ranges)
          (setq end start)))
      ranges)))

(defun my/note-reference--save-grid-note ()
  "Save the source file from an editable note window."
  (interactive)
  (with-current-buffer (buffer-base-buffer)
    (save-buffer)))

(defvar my/note-reference-grid-mode-map
  (let ((map (make-sparse-keymap)))
    (define-key map [remap save-buffer] #'my/note-reference--save-grid-note)
    map))

(define-minor-mode my/note-reference-grid-mode
  "Enable source-file saving in an editable grid note.")

(defun my/note-reference-random-grid ()
  "Show nine distinct, editable quick notes in a 3-by-3 window grid."
  (interactive)
  (let* ((source (find-file-noselect (my/note-reference--source)))
         (notes (with-current-buffer source
                  (save-restriction
                    (widen)
                    (vconcat (my/note-reference--ranges)))))
         (count (length notes)))
    (when (< count 9)
      (user-error "九宫格需要至少 9 篇笔记，当前有 %d 篇" count))
    (my/note-reference--show-grid
     source
     (cl-loop for index below 9
              for pick = (+ index (random (- count index)))
              for note = (aref notes pick)
              do (aset notes pick (aref notes index))
              collect note)
     "随机笔记")))

(defun my/note-reference--show-grid (source notes title)
  "Show nine note ranges from SOURCE in row order, using TITLE for buffers."
  (let ((configuration (current-window-configuration))
         windows)
    (condition-case nil
        (progn
          (delete-other-windows)
          (let* ((top (selected-window))
                 (middle (split-window top (/ (window-total-height top) 3) 'below))
                 (bottom (split-window middle (/ (window-total-height middle) 2) 'below)))
            (dolist (left (list top middle bottom))
              (let* ((center (split-window left (/ (window-total-width left) 3) 'right))
                     (right (split-window center (/ (window-total-width center) 2) 'right)))
                (push left windows)
                (push center windows)
                (push right windows)))))
      (error
       (set-window-configuration configuration)
       (user-error "当前 Emacs 窗口无法分成 3×3，请放大窗口后重试")))
    (setq windows (nreverse windows))
    (cl-loop for window in windows
             for index from 0
             for note in notes
             do
             (let ((buffer (with-current-buffer source
                             (clone-indirect-buffer
                              (generate-new-buffer-name
                               (format "*%s %d*" title (1+ index)))
                              nil))))
               (with-current-buffer buffer
                 (widen)
                 (narrow-to-region (car note) (cdr note))
                 (setq-local truncate-lines nil)
                 (my/note-reference-grid-mode 1)
                 (add-hook 'post-self-insert-hook #'my/note-reference--after-insert nil t)
                 (jit-lock-register #'my/note-reference--fontify)
                 (goto-char (point-min)))
               (set-window-buffer window buffer)
               (set-window-point window (car note))
               (set-window-start window (car note))))
    windows))

(defun my/note-reference-insert (&optional replace-trigger)
  "Search quick notes and insert a reference at point.
With REPLACE-TRIGGER, replace the two opening parentheses."
  (interactive)
  (let* ((candidates (my/note-reference--candidates))
         (choice (and candidates
                      (completing-read "引用笔记： " candidates nil t))))
    (unless candidates
      (user-error "未找到带时间戳的笔记"))
    (when-let* ((timestamp (cdr (assoc choice candidates))))
      (atomic-change-group
        (when replace-trigger
          (delete-region (- (point) 2) (point)))
        (insert "((" timestamp "))")))))

(defun my/note-reference--follow (button)
  "Jump to the timestamped note represented by BUTTON."
  (my/note-reference--visit (button-get button 'note-timestamp)))

(defun my/note-reference--visit (timestamp)
  "Jump to the quick note identified by TIMESTAMP."
  (let ((target (find-file-noselect (my/note-reference--source)))
        position)
    (with-current-buffer target
      (save-excursion
        (save-restriction
          (widen)
          (goto-char (point-min))
          (when (re-search-forward
                 (concat "^" (regexp-quote timestamp) my/note-reference--header-end)
                 nil t)
            (setq position (line-beginning-position))))))
    (unless position
      (user-error "未找到笔记 %s" timestamp))
    (pop-to-buffer-same-window target)
    (unless (<= (point-min) position (point-max))
      (widen))
    (goto-char position)))

(defun my/note-reference--fontify (beg end)
  "Refresh reference buttons on the lines intersecting BEG and END."
  (save-excursion
    (goto-char end)
    (setq end (line-end-position))
    (goto-char beg)
    (beginning-of-line)
    (let ((pos (point)))
      (while (< pos end)
        (let ((next (next-single-property-change pos 'note-timestamp nil end)))
          (when (get-text-property pos 'note-timestamp)
            (remove-list-of-text-properties
             pos next '(note-timestamp button category keymap face
                        mouse-face help-echo action follow-link)))
          (setq pos next))))
    (while (re-search-forward my/note-reference--link end t)
      (make-text-button (match-beginning 0) (match-end 0)
                        'note-timestamp (match-string-no-properties 1)
                        'face 'link
                        'follow-link t
                        'action #'my/note-reference--follow))))

(defun my/note-reference--after-insert ()
  "Start reference completion after two opening parentheses."
  (when (and (memq last-command-event '(?\( ?（))
             (>= (- (point) (point-min)) 2)
             (member (buffer-substring-no-properties (- (point) 2) (point))
                     '("((" "（（")))
    (my/note-reference-insert t)))

(defun my/note-reference--enclosing-timestamp ()
  "Read the nearest note header on or above the current line."
  (save-excursion
    (save-match-data
      (beginning-of-line)
      (let ((case-fold-search nil)
            timestamp done)
        (while (not done)
          (cond
           ((looking-at my/note-reference--header)
            (setq timestamp (match-string-no-properties 1)
                  done t))
           ((/= (forward-line -1) 0)
            (setq done t))))
        timestamp))))

(defun my/note-reference--at-point ()
  "Return the linked timestamp or the timestamp of the current quick note."
  (save-excursion
    (save-restriction
      (widen)
      (let ((position (point))
            (limit (line-end-position))
            (file (buffer-file-name (or (buffer-base-buffer) (current-buffer))))
            (source (my/note-reference--source))
            (case-fold-search nil)
            linked)
        (beginning-of-line)
        (save-excursion
          (while (and (not linked)
                      (re-search-forward my/note-reference--link limit t))
            (when (<= (match-beginning 0) position (1- (match-end 0)))
              (setq linked (match-string-no-properties 1)))))
        (or (get-char-property position 'note-timestamp)
            linked
            (when (or (bound-and-true-p my/note-reference-grid-mode)
                      (and file
                           (or (equal (expand-file-name file) source)
                               (file-equal-p file source))))
              (my/note-reference--enclosing-timestamp)))))))

(defun my/note-reference-check-at-point ()
  "Report the detected timestamp and file paths without reading note text."
  (interactive)
  (message "笔记：%s | 当前文件：%s | 笔记库：%s"
           (or (my/note-reference--at-point) "未识别")
           (or (buffer-file-name (or (buffer-base-buffer) (current-buffer)))
               "无")
           (my/note-reference--source)))

(defun my/note-reference--backlink-matches (regexp)
  "Return the position and text of each line matching REGEXP."
  (save-excursion
    (save-restriction
      (widen)
      (goto-char (point-min))
      (let (matches)
        (while (re-search-forward regexp nil t)
          (push (list (line-number-at-pos)
                      (- (match-beginning 0) (line-beginning-position))
                      (buffer-substring-no-properties
                       (line-beginning-position) (line-end-position)))
                matches)
          (forward-line 1))
        (nreverse matches)))))

(defun my/note-reference--visit-backlink (button)
  "Open the source location stored in BUTTON."
  (let ((file (button-get button 'source-file))
        (line (button-get button 'source-line))
        (offset (button-get button 'source-offset)))
    (unless (or (get-file-buffer file) (file-readable-p file))
      (user-error "找不到引用文件 %s" file))
    (pop-to-buffer-same-window (find-file-noselect file))
    (widen)
    (goto-char (point-min))
    (forward-line (1- line))
    (forward-char (min offset (- (line-end-position) (point))))))

(defun my/note-reference-backlinks ()
  "List references to the timestamp at point, or prompt for a quick note."
  (interactive)
  (let* ((timestamp
          (or (my/note-reference--at-point)
              (let ((notes (my/note-reference--candidates)))
                (unless notes
                  (user-error "未找到带时间戳的笔记"))
                (cdr (assoc (completing-read "查看反向链接： " notes nil t)
                            notes)))))
         (source (my/note-reference--source))
         (directory (file-name-directory source))
         (files (delete-dups
                 (cons source (directory-files-recursively directory
                                                            "\\.\\(?:org\\|txt\\)\\'"))))
         (regexp (regexp-quote (concat "((" timestamp "))")))
         (results (get-buffer-create "*笔记反向链接*"))
         (count 0))
    (with-current-buffer results
      (special-mode)
      (let ((inhibit-read-only t))
        (erase-buffer)
        (insert (format "引用 %s 的位置\n\n" timestamp))
        (dolist (file files)
          (let ((matches
                 (if-let* ((buffer (get-file-buffer file)))
                     (with-current-buffer buffer
                       (my/note-reference--backlink-matches regexp))
                   (when (file-readable-p file)
                     (with-temp-buffer
                       (insert-file-contents file)
                       (my/note-reference--backlink-matches regexp))))))
            (dolist (match matches)
              (pcase-let ((`(,line ,offset ,contents) match))
                (insert-text-button
                 (format "%s:%d  %s"
                         (file-relative-name file directory) line (string-trim contents))
                 'source-file file 'source-line line 'source-offset offset
                 'follow-link t 'action #'my/note-reference--visit-backlink)
                (insert "\n")
                (setq count (1+ count))))))
        (when (zerop count)
          (insert "没有找到引用。\n"))
        (goto-char (point-min))
        (forward-line 2)))
    (pop-to-buffer results)))

(defun my/note-reference--setup ()
  "Enable quick-note references in the current text buffer."
  (when (and buffer-file-name
             (or (derived-mode-p 'org-mode)
                 (file-in-directory-p buffer-file-name
                                      (file-name-directory (my/note-reference--source)))))
    (add-hook 'post-self-insert-hook #'my/note-reference--after-insert nil t)
    (jit-lock-register #'my/note-reference--fontify)))

(add-hook 'text-mode-hook #'my/note-reference--setup)
(global-set-key (kbd "C-c b") #'my/note-reference-backlinks)

(provide 'init-note-reference)
