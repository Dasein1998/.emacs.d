;;; init-org-path.el --- 让 org 中的文件路径可以直接点击 -*- lexical-binding: t -*-

;;; Commentary:
;;
;; 做两件事：
;;
;; 1. 把 org 缓冲区里的裸文件路径（C:\xxx、~/xxx、./xxx）变成可点击按钮，
;;    鼠标单击或按 RET 即用操作系统默认程序打开，不需要写 [[]]。
;; 2. 见 init-note.el 里的 org-file-apps 设置：让 [[file:...]] 里的
;;    非文本文件（pdf/docx/xlsx/图片/视频…）也交给系统默认程序。
;;
;; 实现上用 jit-lock 在 font-lock 之后给路径加 button，
;; 所以不会破坏 org 自带的高亮（包括 init-note.el 里那段中文强调高亮）。

;;; Code:

(require 'rx)

;; org 的变量与函数；本文件不主动加载 org，只做前向声明以消除编译警告
(defvar org-link-any-re)
(declare-function org-in-regexp "org" (regexp &optional nlines visually))

;;;; 1. 用系统默认程序打开路径

(defun my/open-with-system (path)
  "用操作系统默认程序打开 PATH，文件或目录均可。"
  (interactive "s路径: ")
  (let* ((path (replace-regexp-in-string "[.,;:!?)）]+$" "" path))
         (file (expand-file-name (substitute-in-file-name path))))
    (cond
     ((not (file-exists-p file))
      (message "路径不存在: %s" file))
     ((eq system-type 'windows-nt)
      (w32-shell-execute "open" (convert-standard-filename file)))
     ((eq system-type 'darwin)
      (start-process "open" nil "open" file))
     (t
      (start-process "xdg-open" nil "xdg-open" file)))))

;;;; 2. 路径的正则

(defconst my/path-link--prefix-rx
  '(or (and (any "a-z" "A-Z") ":" (any "\\/") (not (any "\\/")))
       (and "~" (any "\\/"))
       (and "." (zero-or-one ".") (any "\\/")))
  "路径前缀的 rx 形式：盘符(C:\\ C:/)、home(~/) 或 相对路径(./ ../)。
斜杠后必须紧跟非斜杠字符，这样 https:// 里的 s:// 就匹配不上。")

(defconst my/path-link--ascii-rx
  '(one-or-more (not (any "][<>\"|?*,:;!?'" "\r\n\t" nonascii)))
  "纯 ASCII 的路径主体，允许空格，以便匹配 Program Files 这类目录。")

(defconst my/path-link--cjk-rx
  '(one-or-more (not (any "][<>\"|?*,:;!?'" "，。；：、！？（）【】《》「」" space)))
  "可以含中文的路径主体，不含空白，避免吞掉路径后面的中文正文。")

(defconst my/path-link-regexp
  (rx-to-string
   `(or
     ;; A. 纯 ASCII、允许空格、以扩展名收尾
     ;;    （要求扩展名，否则会吞掉路径后面的英文单词）
     (group ,my/path-link--prefix-rx ,my/path-link--ascii-rx
            "." (one-or-more (any "a-z" "A-Z" "0-9")))
     ;; B. 纯 ASCII、允许空格、以斜杠收尾的目录。
     ;;    斜杠之后必须就是行尾（可带尾随空白）。否则说明后面还跟着
     ;;    中文目录名，应当让给下面的 C 去匹配完整路径——否则
     ;;    C:\\a\\Desktop\\项目\\x.mlx 只会匹配到 C:\\a\\Desktop\\
     ;;    尾随空白与行锚点刻意留在分组之外。
     (seq (group ,my/path-link--prefix-rx ,my/path-link--ascii-rx (any "\\/"))
          (zero-or-more blank) line-end)
     ;; C. 允许中文、不含空白
     (group ,my/path-link--prefix-rx ,my/path-link--cjk-rx))
   t)
  "匹配一个文件系统路径，由三条规则按优先级组成。
A、B 两条让 C:\\Program Files\\... 这类含空格的英文路径完整匹配，
C 条负责中文路径与不含空格的一般路径，也负责中英混排的深层目录。

每条规则用 group 1 框出真正的路径，规则 B 尾部的空白与行锚点留在分组外，
使用时取 (match-beginning 1) 与 (match-end 1)。

仍有两种情况无法覆盖，请用 org 原生的 [[file:...]] 语法：
1. 含空格且无扩展名的目录（如 C:\\Program Files，末尾不带斜杠）
2. 含空格的中文路径

注意：正则用 rx 生成而不是手写。Emacs 的正则字符集里写 \\] 会被当成
转义序列，后面的 ] 会提前关闭字符集，导致整个字符集匹配空集。")

;;;; 3. 把路径变成可点击按钮

(defvar my/path-link-map
  (let ((map (make-sparse-keymap)))
    (define-key map [mouse-1] #'push-button)
    (define-key map [mouse-2] #'push-button)
    (define-key map (kbd "RET") #'push-button)
    map)
  "路径按钮的按键映射。")

(defun my/path-link--action (button)
  "按钮动作：用系统默认程序打开按钮所覆盖的路径。"
  (my/open-with-system
   (buffer-substring-no-properties (button-start button) (button-end button))))

(defun my/path-link--make (beg end)
  "在 BEG 到 END 之间创建一个路径按钮。"
  (make-text-button beg end
                    'my/path-link t
                    'face 'org-link
                    'mouse-face 'highlight
                    'help-echo "鼠标点击：用系统默认程序打开"
                    'keymap my/path-link-map
                    'action #'my/path-link--action
                    'follow-link t))

(defun my/path-link--match-bounds ()
  "返回本次匹配中路径的起止位置 (BEG . END)。
三条规则各占一个分组，只有命中的那一条非 nil；规则 B 的尾随空白与
行锚点刻意留在分组之外，所以不会被算进路径。"
  (let ((i 1)
        res)
    (while (and (null res) (<= i 3))
      (when (match-beginning i)
        (setq res (cons (match-beginning i) (match-end i))))
      (setq i (1+ i)))
    res))

(defun my/path-link--fontify (beg end)
  "jit-lock 回调：把 BEG 到 END 区域内的路径变成按钮。"
  (save-excursion
    (goto-char beg)
    (while (re-search-forward my/path-link-regexp end t)
      (let ((bounds (my/path-link--match-bounds)))
        (when bounds
          (let ((mb (car bounds))
                (me (cdr bounds)))
            (save-excursion
              (goto-char mb)
              ;; 跳过 org 自己的链接（[[...]] 内部），避免抢走它的点击行为
              (unless (or (get-char-property mb 'my/path-link)
                          (and (fboundp 'org-in-regexp)
                               (org-in-regexp org-link-any-re)))
                (my/path-link--make mb me)))))))))

(defun my/path-link--remove-all ()
  "移除本模式创建的所有按钮。"
  (with-silent-modifications
    (remove-text-properties (point-min) (point-max)
                            '(my/path-link nil button nil category nil
                              keymap nil action nil follow-link nil
                              mouse-face nil help-echo nil))))

;;;###autoload
(define-minor-mode my/path-link-mode
  "把缓冲区里的文件路径变成可点击按钮。"
  :lighter " Path"
  :init-value nil
  (if my/path-link-mode
      (progn
        (jit-lock-register #'my/path-link--fontify)
        (font-lock-flush)
        (font-lock-ensure))
    (jit-lock-unregister #'my/path-link--fontify)
    (my/path-link--remove-all)
    (font-lock-flush)
    (font-lock-ensure)))

;;;; 4. 在 org 中启用

(with-eval-after-load 'org
  (add-hook 'org-mode-hook #'my/path-link-mode))

(provide 'init-org-path)
;;; init-org-path.el ends here
