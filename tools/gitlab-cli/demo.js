#!/usr/bin/env node

import fs from 'fs';
import { fileURLToPath } from 'url';
import chalk from 'chalk';

function showDemo() {
  console.log(chalk.blue.bold('🎮 iCá Godot CI Pipeline CLI Tool - Demo\n'));
  
  console.log(chalk.cyan('📋 Workflow so sánh:\n'));
  
  console.log(chalk.red.bold('❌ Trước đây (GitLab UI - 4 bước):'));
  console.log(chalk.red('1. Đi tới GitLab UI → Run pipeline trên branch'));
  console.log(chalk.red('2. Chờ generate_pipelines tạo child pipelines'));
  console.log(chalk.red('3. Start apk_<env> / ipa_<env> / cdn_<env>'));
  console.log(chalk.red('4. Start đúng job của build folder cần build\n'));
  
  console.log(chalk.green.bold('✅ Bây giờ (CLI - 1 lệnh):'));
  console.log(chalk.green('npm start\n'));
  
  console.log(chalk.yellow('📊 Interactive demo:'));
  console.log('');
  console.log(chalk.blue('🎮 iCá Godot CI Pipeline Trigger Tool'));
  console.log('');
  console.log(chalk.green('✅ Cấu hình môi trường hợp lệ'));
  console.log(chalk.cyan('? Chọn branch để build: ') + chalk.white('main'));
  console.log(chalk.cyan('? Chọn loại build: ') + chalk.white('📦 CDN Live'));
  console.log(chalk.cyan('? Chọn build target: ') + chalk.white('📁 release/🍎 ios'));
  console.log(chalk.blue('⠋ Đang trigger pipeline cho release/ios...'));
  console.log(chalk.green('✅ Pipeline đã được trigger thành công!'));
  console.log('');
  console.log(chalk.green('📊 Thông tin Pipeline:'));
  console.log(chalk.white('• ID: 12345'));
  console.log(chalk.white('• Branch: main'));
  console.log(chalk.white('• Job Name: cdn-release-ios-live'));
  console.log(chalk.white('• Build Type: cdn-live'));
  console.log(chalk.white('• Target: release/ios'));
  console.log(chalk.white('• OS: ios'));
  console.log(chalk.white('• URL: https://gitlab.zingplay.com/ica/ica_client_gd/-/pipelines/12345'));
  console.log('');
  
  console.log(chalk.blue.bold('🚀 Lợi ích:'));
  console.log(chalk.green('• ⏰ Tiết kiệm thời gian: 5-10 phút → 30 giây'));
  console.log(chalk.green('• 🎯 Precision targeting: Chỉ build config cần thiết'));
  console.log(chalk.green('• 🔄 Không cần chờ generate_pipelines'));
  console.log(chalk.green('• 📱 User-friendly: Interactive prompts'));
  console.log(chalk.green('• 🔐 Secure: Token-based authentication'));
  console.log(chalk.green('• 🧪 Reliable: Validation và error handling'));
  console.log('');
  
  console.log(chalk.blue.bold('🛠️ Để bắt đầu:'));
  console.log(chalk.cyan('1. npm run setup    ') + chalk.gray('# Cấu hình lần đầu'));
  console.log(chalk.cyan('2. npm run validate ') + chalk.gray('# Kiểm tra setup'));
  console.log(chalk.cyan('3. npm start        ') + chalk.gray('# Chạy CLI'));
  console.log('');
  
  console.log(chalk.magenta('✨ From 4-step manual process to 1-command automation!'));
}

// Chỉ chạy khi chạy trực tiếp
function isMainModule() {
  try {
    return fs.realpathSync(process.argv[1]) === fs.realpathSync(fileURLToPath(import.meta.url));
  } catch (error) {
    return false;
  }
}

if (isMainModule()) {
  showDemo();
}

export default { showDemo }; 