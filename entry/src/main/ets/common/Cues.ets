import { media } from '@kit.MediaKit';
import { resourceManager } from '@kit.LocalizationKit';
import { common } from '@kit.AbilityKit';

/** 播放 rawfile/cortana 下的短提示音（on/off/notify/drumroll 等）。 */
export function playCue(ctx: common.UIAbilityContext, name: string): void {
  ctx.resourceManager.getRawFd('cortana/' + name).then((raw: resourceManager.RawFileDescriptor) => {
    media.createAVPlayer().then((av: media.AVPlayer) => {
      av.on('stateChange', (state: media.AVPlayerState) => {
        if (state === 'initialized') {
          av.prepare();
        } else if (state === 'prepared') {
          av.play();
        } else if (state === 'completed' || state === 'stopped') {
          av.release();
        }
      });
      av.on('error', () => {
        av.release();
      });
      const fd: media.AVFileDescriptor = { fd: raw.fd, offset: raw.offset, length: raw.length };
      av.fdSrc = fd;
    }).catch(() => {
    });
  }).catch(() => {
  });
}
