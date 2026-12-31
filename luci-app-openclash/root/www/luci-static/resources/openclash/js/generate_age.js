// Extracted from luasrc/view/openclash/generate_age.htm - edit this file, not the template.
// <%:...%> markers and <%=...%> islands are rendered server-side by the translate_js action.

//<![CDATA[
(function(){
  var algoSelect = document.querySelector('select[name$="config_age_algo"]') || document.querySelector('select[name*="config_age_algo"]');
  var age_public = document.querySelector('input[name$="config_age_public"]') || document.querySelector('input[name*="config_age_public"]');
  var age_secret = document.querySelector('input[name$="config_age_secret"]') || document.querySelector('input[name*="config_age_secret"]');
  if (!algoSelect || !age_public || !age_secret) return;
  var btn = document.createElement('input');
  btn.type = 'button';
  btn.className = 'btn cbi-button cbi-button-apply';
  btn.id = 'cbi-age-generate-btn';
  btn.value = '<%:Generate Age Key%>';
  var parent = algoSelect.parentNode || algoSelect;
  parent.insertBefore(btn, algoSelect.nextSibling);
  var btnStatus = document.createElement('span');
  btnStatus.className = 'oc-flush-status';
  parent.insertBefore(btnStatus, btn.nextSibling);

  var pbtn = document.createElement('input');
  pbtn.type = 'button';
  pbtn.className = 'btn cbi-button cbi-button-apply';
  pbtn.id = 'cbi-age-cal-public-btn';
  pbtn.value = '<%:Calculate Public Key%>';
  var pparent = age_public.parentNode || age_public;
  pparent.appendChild(pbtn);
  var pbtnStatus = document.createElement('span');
  pbtnStatus.className = 'oc-flush-status';
  pparent.appendChild(pbtnStatus);

  function setStatus(el, msg, ok) {
    if (!el) return;
    el.textContent = msg || '';
    el.className = 'oc-flush-status' + (msg && !ok ? ' err' : '');
  }

  btn.onclick = function() {
    if (!ApiCredentialManager.isValid()) return false;
    var algo = (algoSelect && algoSelect.value) ? algoSelect.value : 'keygen';
    setStatus(btnStatus, '', true);
    btn.disabled = true;
    var old = btn.value;
    btn.value = '<%:Generating...%>';
    ApiCredentialManager.post("<%=luci.dispatcher.build_url('admin','services','openclash','generate_age_key')%>", { algo: algo }, function(xhr, data) {
      btn.disabled = false;
      btn.value = old;
      if (ApiCredentialManager.isAuthFailure(xhr, data)) return;
      if (xhr && xhr.status == 200 && data && data.status === 'success') {
        if (age_secret) age_secret.value = data.secret || '';
        if (age_public) age_public.value = data.public || '';
        setStatus(btnStatus, '<%:Generated successfully%>', true);
      } else {
        setStatus(btnStatus, '<%:Failed to generate age key%>', false);
      }
    });
    return false;
  };

  pbtn.onclick = function() {
    if (!ApiCredentialManager.isValid()) return false;
    var secret = age_secret.value.trim();
    setStatus(pbtnStatus, '', true);
    if (!secret) {
      setStatus(pbtnStatus, '<%:Please enter the Age Secret Key to calculate the public key!%>', false);
      return false;
    }
    var old = pbtn.value;
    pbtn.disabled = true;
    pbtn.value = '<%:Generating...%>';
    ApiCredentialManager.post("<%=luci.dispatcher.build_url('admin','services','openclash','cal_age_public_key')%>", { secret: secret }, function(xhr, data) {
      pbtn.disabled = false;
      pbtn.value = old;
      if (ApiCredentialManager.isAuthFailure(xhr, data)) return;
      if (xhr && xhr.status == 200 && data && data.status === 'success') {
        if (age_public) age_public.value = data.public || '';
        setStatus(pbtnStatus, '<%:Calculated successfully%>', true);
      } else {
        setStatus(pbtnStatus, '<%:Failed to calculate public key%>', false);
      }
    });
    return false;
  };
})();
//]]>
