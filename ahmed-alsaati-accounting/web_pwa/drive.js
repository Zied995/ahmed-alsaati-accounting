/**
 * Google Drive Backup & Restore Service (REST API v3 + Google Identity Services)
 * Scope: https://www.googleapis.com/auth/drive.file (secure: only accesses files created by this app)
 */
const DriveBackupService = (() => {
  const SCOPE = 'https://www.googleapis.com/auth/drive.file';
  const FOLDER_NAME = 'AhmedAlSaati_Backups';
  const BACKUP_PREFIX = 'ahmed-alsaati-backup-';

  let tokenClient = null;
  let accessToken = null;
  let tokenExpiresAt = 0;
  let userProfile = null;
  let gsiLoaded = false;

  function loadGsiScript() {
    if (gsiLoaded || window.google?.accounts?.oauth2) {
      gsiLoaded = true;
      return Promise.resolve();
    }
    return new Promise((resolve, reject) => {
      const script = document.createElement('script');
      script.src = 'https://accounts.google.com/gsi/client';
      script.async = true;
      script.defer = true;
      script.onload = () => {
        gsiLoaded = true;
        resolve();
      };
      script.onerror = () => reject(new Error('تعذر تحميل مكتبة تسجيل الدخول من Google. تأكد من الاتصال بالإنترنت.'));
      document.head.appendChild(script);
    });
  }

  function isConnected() {
    return Boolean(accessToken && Date.now() < tokenExpiresAt - 15000);
  }

  function getUserProfile() {
    return userProfile;
  }

  async function requestToken(clientId, prompt = 'consent') {
    const cleanId = (clientId || '').trim();
    if (!cleanId) {
      throw new Error('يرجى إدخال معرف العميل (Google OAuth Client ID) في الإعدادات أولاً.');
    }
    await loadGsiScript();

    return new Promise((resolve, reject) => {
      tokenClient = window.google.accounts.oauth2.initTokenClient({
        client_id: cleanId,
        scope: SCOPE,
        callback: async (response) => {
          if (response.error) {
            reject(new Error('فشل تسجيل الدخول إلى حساب Google: ' + (response.error_description || response.error)));
            return;
          }
          accessToken = response.access_token;
          tokenExpiresAt = Date.now() + Number(response.expires_in || 3600) * 1000;
          try {
            const infoRes = await fetch('https://www.googleapis.com/oauth2/v3/userinfo', {
              headers: { Authorization: `Bearer ${accessToken}` }
            });
            if (infoRes.ok) {
              userProfile = await infoRes.json();
            }
          } catch (_) {
            // Optional profile fetch
          }
          resolve({ accessToken, userProfile });
        },
        error_callback: () => reject(new Error('تم إلغاء نافذة تسجيل الدخول أو تم حظرها من المتصفح.'))
      });
      tokenClient.requestAccessToken({ prompt });
    });
  }

  function signOut() {
    if (accessToken && window.google?.accounts?.oauth2) {
      try {
        window.google.accounts.oauth2.revoke(accessToken, () => {});
      } catch (_) {}
    }
    accessToken = null;
    tokenExpiresAt = 0;
    userProfile = null;
  }

  async function apiFetch(url, options = {}) {
    if (!isConnected()) {
      throw new Error('يرجى تسجيل الدخول إلى حساب Google Drive أولاً.');
    }
    const headers = Object.assign({ Authorization: `Bearer ${accessToken}` }, options.headers || {});
    const res = await fetch(url, { ...options, headers });
    if (!res.ok) {
      const txt = await res.text().catch(() => '');
      throw new Error(`خطأ من Google Drive (${res.status}): ${txt.slice(0, 140)}`);
    }
    return res;
  }

  async function ensureBackupFolder() {
    const q = encodeURIComponent(
      `name = '${FOLDER_NAME}' and mimeType = 'application/vnd.google-apps.folder' and trashed = false`
    );
    const listRes = await apiFetch(`https://www.googleapis.com/drive/v3/files?q=${q}&fields=files(id,name)&pageSize=5`);
    const listData = await listRes.json();
    if (listData.files && listData.files.length > 0) {
      return listData.files[0].id;
    }

    const createRes = await apiFetch('https://www.googleapis.com/drive/v3/files', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        name: FOLDER_NAME,
        mimeType: 'application/vnd.google-apps.folder'
      })
    });
    const created = await createRes.json();
    return created.id;
  }

  async function uploadBackup(payload) {
    const folderId = await ensureBackupFolder();
    const now = new Date();
    const pad = (n) => String(n).padStart(2, '0');
    const stamp = `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}_${pad(now.getHours())}-${pad(now.getMinutes())}-${pad(now.getSeconds())}`;
    const filename = `${BACKUP_PREFIX}${stamp}.json`;

    const metadata = {
      name: filename,
      parents: [folderId],
      mimeType: 'application/json',
      description: `نسخة احتياطية من تطبيق أحمد الساعاتي (${(payload.transactions || []).length} حركة)`
    };

    const boundary = '-------AhmedAlSaatiBackupBoundary';
    const body =
      `--${boundary}\r\n` +
      `Content-Type: application/json; charset=UTF-8\r\n\r\n` +
      JSON.stringify(metadata) + `\r\n` +
      `--${boundary}\r\n` +
      `Content-Type: application/json; charset=UTF-8\r\n\r\n` +
      JSON.stringify(payload, null, 2) + `\r\n` +
      `--${boundary}--`;

    const res = await apiFetch('https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id,name,createdTime,size', {
      method: 'POST',
      headers: { 'Content-Type': `multipart/related; boundary=${boundary}` },
      body
    });
    return await res.json();
  }

  async function listBackups() {
    const folderId = await ensureBackupFolder();
    const q = encodeURIComponent(`'${folderId}' in parents and trashed = false and mimeType = 'application/json'`);
    const res = await apiFetch(
      `https://www.googleapis.com/drive/v3/files?q=${q}&orderBy=createdTime desc&pageSize=30&fields=files(id,name,createdTime,modifiedTime,size,description)`
    );
    const data = await res.json();
    return data.files || [];
  }

  async function downloadBackup(fileId) {
    const res = await apiFetch(`https://www.googleapis.com/drive/v3/files/${encodeURIComponent(fileId)}?alt=media`);
    return await res.json();
  }

  async function deleteBackup(fileId) {
    await apiFetch(`https://www.googleapis.com/drive/v3/files/${encodeURIComponent(fileId)}`, {
      method: 'DELETE'
    });
    return true;
  }

  return {
    isConnected,
    getUserProfile,
    requestToken,
    signOut,
    uploadBackup,
    listBackups,
    downloadBackup,
    deleteBackup
  };
})();
