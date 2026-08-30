import {
  FlutterPlugin,
  Log,
  MethodCall,
  MethodChannel,
} from '@ohos/flutter_ohos';
import { FlutterPluginBinding } from '@ohos/flutter_ohos/src/main/ets/embedding/engine/plugins/FlutterPlugin';
import { MethodResult } from '@ohos/flutter_ohos/src/main/ets/plugin/common/MethodChannel';
import { picker } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';

const TAG = "DownloadPlugin";

export default class DownloadPlugin implements FlutterPlugin {
  private channel?: MethodChannel;

  onAttachedToEngine(binding: FlutterPluginBinding): void {
    this.channel = new MethodChannel(binding.getBinaryMessenger(), "samples.flutter.dev/downloadplugin");
    let that = this;
    this.channel.setMethodCallHandler({
      onMethodCall(call: MethodCall, result: MethodResult) {
        switch (call.method) {
          case "getDownloadPermission":
            that.getDownloadPermission(result);
            break;
          default:
            result.notImplemented();
            break;
        }
      }
    });
  }

  onDetachedFromEngine(binding: FlutterPluginBinding): void {
    this.channel?.setMethodCallHandler(null);
  }

  getUniqueClassName(): string {
    return "DownloadPlugin";
  }

  private getDownloadPermission(result: MethodResult): void {
    let context = getContext(this) as common.UIAbilityContext;
    const documentViewPicker = new picker.DocumentViewPicker(context);
    const documentSaveOptions = new picker.DocumentSaveOptions();
    documentSaveOptions.pickerMode = picker.DocumentPickerMode.DOWNLOAD;
    documentViewPicker.save(documentSaveOptions).then((documentSaveResult: Array<string>) => {
      const uri: string = documentSaveResult[0];
      Log.i(TAG, "documentViewPicker.save succeed, uri = " + uri);
      result.success(uri);
    }).catch((err: BusinessError) => {
      Log.e(TAG, `documentViewPicker.save failed, code = ${err.code}, message = ${err.message}`);
      result.error("UNAVAILABLE", "Download level not available.", null);
    });
  }
}
