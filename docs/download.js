// 依次下载各段，核对原始压缩包的摘要后才允许保存。
const windowsButton = document.getElementById('windows');
windowsButton.onclick = async event => {
    event.preventDefault();
    if (windowsButton.ariaBusy === 'true') return;
    windowsButton.ariaBusy = 'true';
    try {
        const parts = [];
        for (let index = 0; index < 7; index++) {
            windowsButton.textContent = '正在下载 ' + (index + 1) + ' / 7';
            const response = await fetch('Windows.zip' + index + '.bin');
            if (!response.ok) throw new Error('下载中断');
            parts.push(await response.blob());
        }
        const archive = new Blob(parts, {type:'application/zip'});
        const digest = await crypto.subtle.digest('SHA-256', await archive.arrayBuffer());
        const checksum = Array.from(new Uint8Array(digest), value => value.toString(16).padStart(2,'0')).join('');
        if (checksum !== '759a13486a7b436317562d033d0f26e935e80bfc63e618d10630c3f4562200a1') throw new Error('校验失败');
        const link = document.createElement('a');
        link.href = URL.createObjectURL(archive);
        link.download = 'Pixel-Fishing-Windows-x64.zip';
        link.click();
        setTimeout(() => URL.revokeObjectURL(link.href),60000);
        windowsButton.textContent = '重新下载 Windows 版 ↓';
    } catch (error) {
        windowsButton.textContent = '下载失败，点击重试';
    } finally {
        windowsButton.ariaBusy = 'false';
    }
};
