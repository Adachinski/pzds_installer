# Project Zomboid Dedicated Server Installer

このスクリプトは、Ubuntu 環境に Project Zomboid の専用サーバー (unstable 版) をインストールします。サーバーを systemd サービスとして管理し、サーバー本体や mod の更新を同期するために、毎日 6:00、12:00、18:00 に定期再起動を行う設定をインストールします。

## 動作確認環境
- Ubuntu 22.04.5 LTS

## インストール方法

1. このリポジトリをクローンまたはダウンロードしてください。
2. root 権限でインストーラーを実行します:
   ```bash
   sudo ./bin/install-pzserver.sh
   ```
3. (オプション) 管理者パスワードを環境変数またはプロンプトで設定:
   ```bash
   sudo PZ_ADMIN_PASSWORD=your_password ./bin/install-pzserver.sh
   ```
   設定しない場合、インストール中にプロンプトが表示されます。空のままにすると、管理者パスワードの設定をスキップします。

4. (オプション) systemd ディレクトリをカスタム指定:
   ```bash
   sudo ./bin/install-pzserver.sh --system-dir /path/to/systemd/files
   ```

インストーラーは以下の処理を行います:
- サービスユーザー (`pzserver`) を作成。
- 必要なパッケージ (例: SteamCMD の依存関係) をインストール。
- SteamCMD と Project Zomboid サーバー (unstable ブランチ) をダウンロード・インストール。
- systemd ユニットファイルを `/etc/systemd/system/` にコピーし、有効化。

## 使用方法

- サーバー起動: `sudo systemctl start pzserver`
- サーバー停止: `sudo systemctl stop pzserver`
- ステータス確認: `sudo systemctl status pzserver`
- ログ表示: `sudo journalctl -u pzserver -f`

サーバーは `pzserver-restart.timer` により、毎日 6:00、12:00、18:00 に自動再起動します。

## 設定

- サーバーファイルのインストール先: `/home/pzserver/pzserver/`
- 設定ファイル: `/home/pzserver/Zomboid/Server/servertest.ini`
- 管理者パスワード: インストール時に設定、または設定ファイルを手動編集。
