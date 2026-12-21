/**
 * 工具箱图标：改用 Windows 10 的 Segoe MDL2 Assets 图标字体（字形码对应 WP10 同款）。
 * kind 与旧版保持一致，调用方不用改。
 */
@Component
export struct WpIcon {
  @Prop kind: string = 'apps';
  @Prop iconSize: number = 32;
  @Prop bgColor: string = '#1F1F1F';

  private glyph(): string {
    if (this.kind === 'calc') {
      return '\uE8EF';
    }
    if (this.kind === 'mail') {
      return '\uE715';
    }
    if (this.kind === 'calendar') {
      return '\uE787';
    }
    if (this.kind === 'settings') {
      return '\uE713';
    }
    if (this.kind === 'info') {
      return '\uE946';
    }
    if (this.kind === 'files') {
      return '\uE8B7';
    }
    if (this.kind === 'file') {
      return '\uE7C3';
    }
    if (this.kind === 'video') {
      return '\uE714';
    }
    if (this.kind === 'phone') {
      return '\uE717';
    }
    if (this.kind === 'apps') {
      return '\uE8A9';
    }
    if (this.kind === 'clock') {
      return '\uE823';
    }
    if (this.kind === 'weather') {
      return '\uE706';
    }
    if (this.kind === 'photo') {
      return '\uE8B9';
    }
    if (this.kind === 'music') {
      return '\uE8D6';
    }
    if (this.kind === 'sms') {
      return '\uE8BD';
    }
    if (this.kind === 'dial') {
      return '\uE717';
    }
    if (this.kind === 'folder') {
      return '\uE8B7';
    }
    if (this.kind === 'people') {
      return '\uE716';
    }
    if (this.kind === 'terminal') {
      return '\uE756';
    }
    if (this.kind === 'vm') {
      return '\uE7F4';
    }
    return '\uE71D';
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.kind === 'cortana') {
        Image($rawfile('cortana/cortana_icon.png'))
          .width(this.iconSize)
          .height(this.iconSize)
          .objectFit(ImageFit.Contain)
      } else {
        Text(this.glyph())
          .fontSize(this.iconSize)
          .fontFamily('SegoeMDL2')
          .fontColor('#FFFFFF')
          .textAlign(TextAlign.Center)
          .width(this.iconSize)
          .height(this.iconSize)
          .lineHeight(this.iconSize)
      }
    }
    .width(this.iconSize)
    .height(this.iconSize)
  }
}
