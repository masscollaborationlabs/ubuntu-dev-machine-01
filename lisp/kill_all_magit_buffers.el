(defun kill-all-magit-buffers ()
  "Kill all buffers associated with Magit."
  (interactive)
  (dolist (buffer (buffer-list))
    (when (with-current-buffer buffer
            (derived-mode-p 'magit-mode))
      (kill-buffer buffer))))
