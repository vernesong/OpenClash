// Extracted from luasrc/view/openclash/upload.htm - edit this file, not the template.
// <%:...%> markers and <%=...%> islands are rendered server-side by the translate_js action.

//<![CDATA[

(function() {
	var result = document.getElementById('upload-result');
	var defaultNote = document.getElementById('upload-note-default');
	if (result && defaultNote && !result.classList.contains('oc-hidden')) {
		defaultNote.classList.add('oc-hidden');
		setTimeout(function() {
			result.classList.add('oc-hidden');
			defaultNote.classList.remove('oc-hidden');
		}, 10000);
	}

	var typeSel = document.getElementById('file_type');
	var fileInput = document.getElementById('ulfile');
	var submitBtn = document.getElementById('upload-submit');
	var submitLabel = document.getElementById('upload-submit-label');

	var noteDefault = document.getElementById('upload-note-default');
	var helpTexts = {
		'config': '<%:Profiles are saved to the config directory (/etc/openclash/config)%>',
		'proxy-provider': '<%:Proxy provider files are saved to /etc/openclash/proxy_provider%>',
		'rule-provider': '<%:Rule provider files are saved to /etc/openclash/rule_provider%>',
		'clash_meta': '<%:Core files are extracted to /etc/openclash/core%>',
		'backup-file': '<%:Restore settings from a full backup or a backup excluding cores%>'
	};

	function updateHelp() {
		if (noteDefault && typeSel) noteDefault.textContent = helpTexts[typeSel.value] || helpTexts.config;
	}

	function fileAccept() {
		var t = typeSel ? typeSel.value : 'config';
		return (t === 'clash_meta' || t === 'backup-file') ? '.tar.gz' : '';
	}

	function updateSubmitState() {
		if (!fileInput || !submitBtn) return;
		var f = fileInput.files && fileInput.files[0];
		if (!f) {
			submitBtn.disabled = true;
			submitLabel.textContent = '<%:Upload%>';
			return;
		}
		submitBtn.disabled = false;
		submitLabel.textContent = '<%:Upload%>' + ' ' + f.name;
	}

	if (typeSel && fileInput) {
		fileInput.setAttribute('accept', fileAccept());
		typeSel.addEventListener('change', function() {
			fileInput.value = '';
			fileInput.setAttribute('accept', fileAccept());
			updateSubmitState();
			updateHelp();
		});
		fileInput.addEventListener('change', updateSubmitState);
		updateSubmitState();
		updateHelp();
	}

	var dropBar = document.querySelector('.upload-bar');
	if (dropBar && fileInput) {
		['dragenter', 'dragover'].forEach(function(evt) {
			dropBar.addEventListener(evt, function(e) {
				e.preventDefault();
				dropBar.classList.add('drag-over');
			});
		});
		['dragleave', 'drop'].forEach(function(evt) {
			dropBar.addEventListener(evt, function(e) {
				e.preventDefault();
				dropBar.classList.remove('drag-over');
			});
		});
		dropBar.addEventListener('drop', function(e) {
			if (e.dataTransfer && e.dataTransfer.files && e.dataTransfer.files.length > 0) {
				fileInput.files = e.dataTransfer.files;
				updateSubmitState();
			}
		});
	}
})();

function uploadShowResult(message, isError)
{
	var result = document.getElementById('upload-result');
	var defaultNote = document.getElementById('upload-note-default');
	if (!result || !defaultNote) return;
	result.textContent = message;
	result.classList.toggle('err', !!isError);
	result.classList.remove('oc-hidden');
	defaultNote.classList.add('oc-hidden');
	setTimeout(function() {
		result.classList.add('oc-hidden');
		defaultNote.classList.remove('oc-hidden');
	}, 10000);
}

function backup_all_file(btn)
{
	ocSetBtnLoading(btn, true);
	ApiCredentialManager.download('<%=luci.dispatcher.build_url("admin", "services", "openclash", "backup")%>', {
		filename: 'Backup-OpenClash.tar.gz'
	}, function(result) {
		ocSetBtnLoading(btn, false);
		if (result && result.authFailed) return;
		if (result && result.ok) {
			ocDownloadBlob(result.blob, result.filename, 1000);
			uploadShowResult('<%:Backup downloaded%>: ' + result.filename, false);
		} else {
			uploadShowResult('<%:Backup failed!%>', true);
		}
	});
	return false;
};
//]]>
