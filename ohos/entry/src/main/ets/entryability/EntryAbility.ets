
import { FlutterAbility, FlutterEngine } from '@ohos/flutter_ohos';
import { GeneratedPluginRegistrant } from '../plugins/GeneratedPluginRegistrant';
import DownloadPlugin from './DownloadPlugin';

export default class EntryAbility extends FlutterAbility {
  private downloadPlugin?: DownloadPlugin

  configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    GeneratedPluginRegistrant.registerWith(flutterEngine)
    this.downloadPlugin = new DownloadPlugin()
    this.addPlugin(this.downloadPlugin)
  }
}
