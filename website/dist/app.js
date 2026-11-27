// 展示文案只描述已核实的客户端能力。
const views = {
  cinema: { title: '好故事，值得沉浸。', description: '影视分类、短剧与直播，各有自己的位置。配合搜索、收藏与播放记录，让下一次打开更有方向。', points: ['按分类浏览，找到想看的内容', '收藏与历史，留住你的片单', '播放进度记录，接着上次看'], image: 'assets/app-home.png', alt: '帧盒文音影视首页实机截图', mark: '▶' },
  music: { title: '让音乐，接管这一刻。', description: '从音乐发现页开始，探索榜单、搜索歌曲，管理收藏与播放队列。在熟悉的界面里，找到适合此刻的声音。', points: ['搜索音乐，发现不同的声音', '收藏与播放队列，安排聆听顺序', '文音入口，一键切换音乐与阅读'], image: 'assets/app-music.png', alt: '帧盒文音音乐发现页实机截图', mark: '♫' }
};
document.querySelectorAll('[data-view]').forEach(button => {
  button.addEventListener('click', () => {
    const view = views[button.dataset.view];
    document.querySelectorAll('[data-view]').forEach(item => {
      const selected = item === button;
      item.classList.toggle('active', selected);
      item.setAttribute('aria-pressed', String(selected));
    });
    document.getElementById('feature-title').textContent = view.title;
    document.getElementById('feature-description').textContent = view.description;
    document.getElementById('feature-mark').textContent = view.mark;
    document.getElementById('feature-points').replaceChildren(...view.points.map(text => {
      const li = document.createElement('li'); li.textContent = text; return li;
    }));
    const image = document.getElementById('feature-image'); image.src = view.image; image.alt = view.alt;
  });
});
// 只推荐系统，不猜测 Mac 芯片架构，也不会自动发起下载。
const agent = navigator.userAgent;
const platform = /Android/i.test(agent) ? 'android' : /iPhone|iPad|iPod/i.test(agent) || (/Mac/i.test(agent) && navigator.maxTouchPoints > 1) ? 'ios' : /Mac/i.test(agent) ? 'mac' : /Windows/i.test(agent) ? 'windows' : /Linux/i.test(agent) ? 'linux' : null;
if (platform) {
  document.querySelector(`[data-platform="${platform}"]`).classList.add('recommended');
  const names = { android: 'Android', ios: 'iOS / iPadOS', mac: 'macOS', windows: 'Windows', linux: 'Linux' };
  document.getElementById('device-hint').textContent = `你可能正在使用 ${names[platform]}${platform === 'mac' ? '，请按实际芯片选择版本' : '，已为你标记对应版本'}。`;
}
document.getElementById('year').textContent = String(new Date().getFullYear());
