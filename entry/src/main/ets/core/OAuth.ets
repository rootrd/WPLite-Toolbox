import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';

const AUTH_BASE: string = 'https://login.microsoftonline.com/consumers/oauth2/v2.0';
export const MS_SCOPE: string =
  'https://outlook.office.com/IMAP.AccessAsUser.All https://outlook.office.com/SMTP.Send offline_access';

export interface DevCode {
  device_code: string;
  user_code: string;
  verification_uri: string;
  expires_in: number;
  interval: number;
  message: string;
}

export interface MsToken {
  token_type: string;
  scope: string;
  access_token: string;
  refresh_token: string;
  expires_in: number;
  error: string;
  error_description: string;
}

export class MsAuth {
  private static async post(url: string, body: string): Promise<string> {
    const req: http.HttpRequest = http.createHttp();
    const opt: http.HttpRequestOptions = {
      method: http.RequestMethod.POST,
      header: { 'Content-Type': 'application/x-www-form-urlencoded' },
      extraData: body,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 20000,
      readTimeout: 20000
    };
    try {
      const res: http.HttpResponse = await req.request(url, opt);
      const txt: string = String(res.result);
      if (res.responseCode >= 500) {
        throw new Error('微软服务器错误 HTTP ' + String(res.responseCode));
      }
      return txt;
    } catch (e) {
      const be: BusinessError = e as BusinessError;
      throw new Error('网络请求失败：' + (be.message !== undefined ? be.message : String(e)));
    } finally {
      req.destroy();
    }
  }

  static async deviceCode(clientId: string): Promise<DevCode> {
    const body: string = 'client_id=' + clientId + '&scope=' + MS_SCOPE.split(' ').join('%20');
    const txt: string = await MsAuth.post(AUTH_BASE + '/devicecode', body);
    const d: DevCode = JSON.parse(txt) as DevCode;
    if (d.device_code === undefined || d.device_code.length === 0) {
      throw new Error('获取设备代码失败：' + txt.substring(0, 160));
    }
    return d;
  }

  static async poll(clientId: string, deviceCode: string): Promise<MsToken> {
    const body: string = 'grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Adevice_code' +
      '&client_id=' + clientId + '&device_code=' + deviceCode;
    const txt: string = await MsAuth.post(AUTH_BASE + '/token', body);
    return JSON.parse(txt) as MsToken;
  }

  static async refresh(clientId: string, rt: string): Promise<MsToken> {
    const body: string = 'grant_type=refresh_token&client_id=' + clientId + '&refresh_token=' + rt +
      '&scope=' + MS_SCOPE.split(' ').join('%20');
    const txt: string = await MsAuth.post(AUTH_BASE + '/token', body);
    return JSON.parse(txt) as MsToken;
  }
}
