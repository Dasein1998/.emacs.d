;;; init-note-semantic.el --- Semantic search for quick notes -*- lexical-binding: t -*-

(require 'init-note-reference)
(require 'cl-lib)
(require 'json)
(require 'seq)
(require 'url)
(require 'url-http)

(defcustom my/note-semantic-provider 'dashscope
  "Embedding provider used to index new or changed notes."
  :type '(choice (const dashscope) (const openai) (const ollama))
  :group 'applications)

(defcustom my/note-semantic-dashscope-endpoint
  "https://dashscope.aliyuncs.com/compatible-mode/v1/embeddings"
  "DashScope embeddings endpoint for the region that issued the API key."
  :type 'string
  :group 'applications)

(defvar my/note-semantic--dashscope-session-key nil)

(defun my/note-semantic--key-file ()
  "Return the ignored local key file for the active cloud provider."
  (when (memq my/note-semantic-provider '(dashscope openai))
    (expand-file-name (format "var/note-semantic/%s.key" my/note-semantic-provider)
                      user-emacs-directory)))

(defun my/note-semantic--api-key ()
  "Read the saved key, falling back to the environment or a session prompt."
  (when-let* ((file (my/note-semantic--key-file)))
    (or (when (file-readable-p file)
          (with-temp-buffer
            (insert-file-contents file)
            (let ((key (string-trim (buffer-string))))
              (unless (string-empty-p key) key))))
        (pcase my/note-semantic-provider
          ('dashscope
           (or (getenv "DASHSCOPE_API_KEY")
               my/note-semantic--dashscope-session-key
               (setq my/note-semantic--dashscope-session-key
                     (read-passwd "百炼 API 密钥： "))))
          ('openai (getenv "OPENAI_API_KEY"))))))

(defun my/note-semantic-save-api-key ()
  "Save the active provider's API key to a local, Git-ignored file."
  (interactive)
  (my/note-semantic--run
   (lambda ()
     (let* ((file (or (my/note-semantic--key-file)
                      (user-error "当前向量服务无需 API 密钥")))
            (key (string-trim (read-passwd "保存向量服务 API 密钥： "))))
       (when (or (string-empty-p key) (string-match-p "[[:space:][:cntrl:]]" key))
         (user-error "API 密钥为空或含有空白字符"))
       (make-directory (file-name-directory file) t)
       (let ((temporary (make-temp-file (concat file ".")))
             (coding-system-for-write 'utf-8-unix))
         (unwind-protect
             (progn
               (write-region (concat key "\n") nil temporary nil 'silent)
               (rename-file temporary file t))
           (when (file-exists-p temporary)
             (delete-file temporary))))
       (message "已保存 %s 的本地 API 密钥" my/note-semantic-provider)))))

(defun my/note-semantic--model ()
  (pcase my/note-semantic-provider
    ('dashscope "qwen3.7-text-embedding-flash")
    ('openai "text-embedding-3-small")
    ('ollama "qwen3-embedding:0.6b")))

(defun my/note-semantic--request-json (texts)
  "Encode TEXTS as ASCII JSON so Emacs HTTP can send the exact bytes."
  (replace-regexp-in-string
   (rx nonascii)
   (lambda (character)
     (let ((code (aref character 0)))
       (if (<= code #xffff)
           (format "\\u%04x" code)
         (let ((offset (- code #x10000)))
           (format "\\u%04x\\u%04x"
                   (+ #xd800 (ash offset -10))
                   (+ #xdc00 (logand offset #x3ff)))))))
   (json-encode `((model . ,(my/note-semantic--model))
                  (input . ,(vconcat texts))))
   t t))

(defun my/note-semantic--request (texts retrieve)
  "Call RETRIEVE with the endpoint and request settings for TEXTS."
  (let* ((cloud (memq my/note-semantic-provider '(dashscope openai)))
         (key (my/note-semantic--api-key))
         (endpoint (pcase my/note-semantic-provider
                     ('dashscope my/note-semantic-dashscope-endpoint)
                     ('openai "https://api.openai.com/v1/embeddings")
                     ('ollama "http://127.0.0.1:11434/api/embed")))
         (url-request-method "POST")
         (url-debug nil)
         (url-request-extra-headers
          (cons '("Content-Type" . "application/json; charset=utf-8")
                (when cloud
                  (unless (and key (not (string-empty-p key)))
                    (user-error "缺少 %s"
                                (if (eq my/note-semantic-provider 'dashscope)
                                    "DASHSCOPE_API_KEY" "OPENAI_API_KEY")))
                  (list (cons "Authorization" (concat "Bearer " key))))))
         (url-proxy-services (if cloud url-proxy-services
                               '(("no_proxy" . "127\\.0\\.0\\.1"))))
         (url-request-data (my/note-semantic--request-json texts)))
    (condition-case err
        (funcall retrieve endpoint)
      (error
       (user-error "无法连接向量服务（%s），请检查网络和接口地址" (car err))))))

(defun my/note-semantic--embed (texts)
  "Return embeddings for a single connection test."
  (my/note-semantic--read-response
   (my/note-semantic--request texts
     (lambda (endpoint) (url-retrieve-synchronously endpoint t t 60)))
   texts))

(defun my/note-semantic--read-response (response texts)
  "Read the vectors for TEXTS and dispose of RESPONSE."
  (let ((cloud (memq my/note-semantic-provider '(dashscope openai))))
    (unless (buffer-live-p response)
      (user-error "嵌入服务连接失败或超时，请重试"))
    (unwind-protect
        (with-current-buffer response
          (let* ((status url-http-response-status)
                 (payload
                  (when url-http-end-of-headers
                    (condition-case nil
                        (let ((body (buffer-substring-no-properties
                                     url-http-end-of-headers (point-max))))
                          (json-parse-string
                           (if (multibyte-string-p body)
                               body
                             (decode-coding-string body 'utf-8))))
                      (json-error nil))))
                 (api-error (and (hash-table-p payload) (gethash "error" payload)))
                 (code (and (hash-table-p api-error) (gethash "code" api-error))))
            (unless (equal status 200)
              (when (and (memq status '(401 403))
                         (eq my/note-semantic-provider 'dashscope))
                (setq my/note-semantic--dashscope-session-key nil))
              (user-error "向量请求失败（HTTP %s%s）%s"
                          (or status "未知")
                          (if (and (stringp code) (< (length code) 65)
                                   (string-match-p
                                    (rx string-start (+ (any alnum "_.-")) string-end)
                                    code))
                              (concat "，" code)
                            "")
                          (if (memq status '(401 403))
                              "，请核对密钥以及接口的地域和业务空间"
                            "")))
            (unless (hash-table-p payload)
              (user-error "向量服务返回的响应不是有效的 JSON 对象"))
            (let ((vectors
                   (if cloud
                       (let ((result (make-vector (length texts) nil)))
                         (seq-doseq (item (gethash "data" payload))
                           (let ((index (gethash "index" item)))
                             (unless (and (integerp index) (<= 0 index)
                                          (< index (length result))
                                          (null (aref result index)))
                               (user-error "嵌入服务返回了无效的索引"))
                             (aset result index (gethash "embedding" item))))
                         result)
                     (gethash "embeddings" payload))))
              (unless (and (vectorp vectors) (= (length vectors) (length texts))
                           (seq-every-p (lambda (v)
                                          (and (vectorp v) (> (length v) 0)
                                               (seq-every-p #'numberp v)))
                                        vectors))
                (user-error "嵌入服务返回的向量不完整"))
              vectors)))
      (kill-buffer response))))

(defconst my/note-semantic--worker-file
  (expand-file-name "note-semantic-worker.py" (file-name-directory load-file-name)))

(defun my/note-semantic--cache-file ()
  (expand-file-name
   (concat "var/note-semantic/"
           (secure-hash 'sha256 (concat (my/note-semantic--model) "\n"
                                        (my/note-reference--source)))
           ".json")
   user-emacs-directory))

(defvar my/note-semantic--worker nil)

(defun my/note-semantic--start-worker (mode args callback)
  "Start MODE with ARGS outside Emacs and pass its result to CALLBACK."
  (when (and my/note-semantic--worker (process-live-p my/note-semantic--worker))
    (user-error "笔记向量任务正在运行"))
  (let ((python (or (executable-find "python.exe") (executable-find "python3")
                    (executable-find "python")))
        (buffer (generate-new-buffer " *note-semantic-worker*")))
    (unless python
      (kill-buffer buffer)
      (user-error "未找到 Python 3"))
    (condition-case err
        (setq my/note-semantic--worker
              (make-process
               :name "note-semantic-worker" :buffer buffer :noquery t
               :connection-type 'pipe :coding 'utf-8-unix
               :command (append (list python my/note-semantic--worker-file mode
                                      (my/note-reference--source)
                                      (my/note-semantic--cache-file))
                                args)
               :sentinel
               (lambda (process _event)
                 (when (memq (process-status process) '(exit signal))
                   (unwind-protect
                       (my/note-semantic--run
                        (lambda ()
                          (unless (zerop (process-exit-status process))
                            (user-error "笔记向量进程退出（%d）" (process-exit-status process)))
                          (let* ((result (with-current-buffer buffer
                                           (goto-char (point-min))
                                           (json-parse-buffer)))
                                 (failure (gethash "error" result)))
                            (when failure (user-error "笔记向量任务失败（%s）" failure))
                            (funcall callback result))))
                     (when (buffer-live-p buffer) (kill-buffer buffer)))))))
      (error
       (kill-buffer buffer)
       (signal (car err) (cdr err))))))

(defun my/note-semantic-update-index ()
  "Update embeddings for saved notes using a separate Python process."
  (interactive)
  (my/note-semantic--run
   (lambda ()
     (let* ((process-environment (copy-sequence process-environment))
            (endpoint
             (pcase my/note-semantic-provider
               ('dashscope my/note-semantic-dashscope-endpoint)
               ('openai "https://api.openai.com/v1/embeddings")
               ('ollama "http://127.0.0.1:11434/api/embed")))
            (key (my/note-semantic--api-key)))
       (unless (or (eq my/note-semantic-provider 'ollama)
                   (and key (not (string-empty-p key))))
         (user-error "缺少向量服务 API 密钥"))
       (when key (setenv "NOTE_SEMANTIC_API_KEY" key))
       (my/note-semantic--start-worker
        "update" (list endpoint (my/note-semantic--model)
                       (symbol-name my/note-semantic-provider))
        (lambda (result)
          (message "笔记向量已更新（%d 篇），按 C-c s 查询" (gethash "updated" result))))
       (message "后台正在更新已保存笔记的向量，可以继续编辑")))))

(defvar-local my/note-semantic--origin nil)

(defun my/note-semantic--insert-result ()
  "Insert the selected similar note link at the original query location."
  (interactive)
  (let ((timestamp (get-text-property (line-beginning-position) 'note-timestamp))
        (origin my/note-semantic--origin))
    (unless (and timestamp (marker-buffer origin))
      (user-error "请选择一条相似笔记，并保留原笔记缓冲区"))
    (pop-to-buffer-same-window (marker-buffer origin))
    (goto-char origin)
    (insert "((" timestamp "))")))

(defun my/note-semantic--show-results (result origin)
  (when (eq (gethash "needs_index" result) t)
    (user-error "当前笔记还没有向量，请保存后运行 M-x my/note-semantic-update-index"))
  (let ((buffer (get-buffer-create "*相似笔记*"))
        (matches (gethash "matches" result)))
    (with-current-buffer buffer
      (special-mode)
      (setq-local my/note-semantic--origin origin)
      (use-local-map (copy-keymap special-mode-map))
      (local-set-key (kbd "i") #'my/note-semantic--insert-result)
      (let ((inhibit-read-only t))
        (erase-buffer)
        (if (seq-empty-p matches)
            (insert "暂无可比较的已索引笔记。\n")
          (seq-doseq (match matches)
            (let ((id (aref match 0)))
              (insert-text-button
               (concat id "  " (aref match 1))
               'note-timestamp id 'follow-link t
               'action #'my/note-reference--follow)
              (insert "\n"))))
        (when (> (gethash "pending" result 0) 0)
          (insert (format "\n%d 篇笔记尚未更新向量。\n" (gethash "pending" result))))
        (goto-char (point-min))))
    (pop-to-buffer buffer)))

(defun my/note-semantic--search (timestamp origin)
  "Search for TIMESTAMP and retain ORIGIN for inserting a link."
  (my/note-semantic--start-worker
   "search" (list timestamp)
   (lambda (result) (my/note-semantic--show-results result origin)))
  (message "正在后台查找相似笔记…"))

(defun my/note-semantic--choose-note (result origin)
  "Display notes from RESULT with buttons to search from ORIGIN."
  (let ((notes (gethash "notes" result))
        (buffer (get-buffer-create "*选择相似笔记的查询对象*")))
    (when (seq-empty-p notes)
      (user-error "笔记文件中没有可识别的时间戳"))
    (with-current-buffer buffer
      (special-mode)
      (let ((inhibit-read-only t))
        (erase-buffer)
        (insert "按 C-s 搜索笔记，按 RET 查找所选笔记的相似项。\n\n")
        (seq-doseq (entry notes)
          (insert-text-button
           (concat (aref entry 0) "  " (aref entry 1))
           'note-timestamp (aref entry 0)
           'follow-link t
           'action (lambda (button)
                     (my/note-semantic--run
                      (lambda ()
                        (my/note-semantic--search
                         (button-get button 'note-timestamp) origin)))))
          (insert "\n"))
        (goto-char (point-min))
        (forward-line 2)))
    (pop-to-buffer buffer)))

(defun my/note-semantic--find ()
  "Find similar notes using the saved index."
  (let ((timestamp (my/note-reference--at-point))
        (origin (point-marker)))
    (if timestamp
        (my/note-semantic--search timestamp origin)
      (my/note-semantic--start-worker
       "list" nil
       (lambda (result)
         (my/note-semantic--choose-note result origin)))
      (message "正在后台读取笔记列表…"))))
(defun my/note-semantic--run (operation)
  "Run OPERATION and report errors without printing request data."
  (let ((debug-on-error nil)
        (debug-on-signal nil)
        (backtrace-on-error-noninteractive nil))
    (condition-case err
        (funcall operation)
      (user-error (message "%s" (cadr err)))
      (error
       (message "相似笔记失败（%s%s）"
                (car err)
                (if (and (eq (car err) 'wrong-type-argument)
                         (symbolp (cadr err)))
                    (format "，需要 %s" (cadr err))
                  ""))))))

(defun my/note-semantic-find ()
  "Find similar quick notes and jump to or reference one."
  (interactive)
  (my/note-semantic--run #'my/note-semantic--find))

(defun my/note-semantic--show-grid (timestamp result)
  "Place TIMESTAMP in the center of an editable grid of search RESULTs."
  (when (eq (gethash "needs_index" result) t)
    (user-error "当前笔记还没有向量，请保存后运行 M-x my/note-semantic-update-index"))
  (let* ((matches (gethash "matches" result))
         (ids (mapcar (lambda (entry) (aref entry 0)) matches))
         (source (find-file-noselect (my/note-reference--source)))
         (ranges (make-hash-table :test 'equal)))
    (unless (= (length ids) 8)
      (user-error "目前只有 %d 篇可比较的笔记，请先更新向量索引" (length ids)))
    (with-current-buffer source
      (save-excursion
        (save-restriction
          (widen)
          (dolist (range (my/note-reference--ranges))
            (goto-char (car range))
            (when (looking-at my/note-reference--header)
              (puthash (match-string-no-properties 1) range ranges))))))
    (let ((ordered (append (seq-take ids 4) (list timestamp) (nthcdr 4 ids))))
      (select-window
       (nth 4 (my/note-reference--show-grid
               source
               (mapcar (lambda (id)
                         (or (gethash id ranges)
                             (user-error "找不到笔记 %s，请保存并更新向量索引" id)))
                       ordered)
               "相似笔记"))))))

(defun my/note-semantic-grid ()
  "Show the current note surrounded by its eight closest indexed notes."
  (interactive)
  (my/note-semantic--run
   (lambda ()
     (let ((timestamp (or (my/note-reference--at-point)
                          (user-error "请把光标放在要作为中心的笔记或引用上")))
           (window (selected-window)))
       (my/note-semantic--start-worker
        "search" (list timestamp "8")
        (lambda (result)
          (unless (window-live-p window)
            (user-error "原窗口已关闭，请重新运行相似笔记九宫格"))
          (select-window window)
          (my/note-semantic--show-grid timestamp result)))
       (message "正在后台查找九宫格的相似笔记…")))))

(defun my/note-semantic-test-connection ()
  "Test the embedding service using sample text instead of a real note."
  (interactive)
  (my/note-semantic--run
   (lambda ()
     (let* ((texts '("这是一条连接测试。"))
            (request (my/note-semantic--request-json texts)))
       (unless (and (not (string-match-p (rx nonascii) request))
                    (equal (gethash "input" (json-parse-string request))
                           (vconcat texts)))
         (user-error "本地 JSON 编码检查未通过，请确认已加载最新配置"))
       (let ((vectors (my/note-semantic--embed texts)))
         (message "本地 JSON 编码检查通过，向量服务连接成功（%s，%d 维）"
                  (my/note-semantic--model) (length (aref vectors 0))))))))

(defun my/note-semantic-check-config ()
  "Report the loaded implementation and check JSON encoding without networking."
  (interactive)
  (let* ((sample "中文😀")
         (body (my/note-semantic--request-json (list sample)))
         (decoded (gethash "input" (json-parse-string body))))
    (unless (and (not (string-match-p (rx nonascii) body))
                 (equal decoded (vector sample)))
      (user-error "请求编码自检失败"))
    (message "请求编码自检通过 | %s | %s"
             (my/note-semantic--model)
             (symbol-file 'my/note-semantic--request-json 'defun))))

(global-set-key (kbd "C-c s") #'my/note-semantic-find)

(provide 'init-note-semantic)
