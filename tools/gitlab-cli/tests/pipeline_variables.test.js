import assert from 'node:assert/strict';
import test from 'node:test';

import { buildPipelineVariables, parseBuildConfig } from '../GitHandler.js';


function asObject(variables) {
  return Object.fromEntries(variables.map(({ key, value }) => [key, value]));
}


test('apk sends the folder without BUILD_OS and nothing else from .env', () => {
  const { variables, os, jobName } = buildPipelineVariables(
    { buildType: 'apk-live', buildTarget: 'release' },
    { ACCESS_TOKEN: 'must-not-be-sent', GITLAB_PROJECT_ID: 'must-not-be-sent' }
  );
  assert.deepEqual(asObject(variables), {
    TRIGGER_SOURCE: 'cli',
    BUILD_TYPE: 'apk',
    ENVIRONMENT: 'live',
    BUILD_FOLDER_CLI: 'release',
    JOB_NAME_CLI: 'apk-release-live',
    ENABLE_RELEASE_LOG: 'false'
  });
  assert.equal(os, null);
  assert.equal(jobName, 'apk-release-live');
});


test('ipa sends the folder of .build/<folder>/ios', () => {
  const { variables } = buildPipelineVariables({ buildType: 'ipa-sandbox', buildTarget: 'dev1' }, {});
  const sent = asObject(variables);
  assert.equal(sent.BUILD_TYPE, 'ipa');
  assert.equal(sent.ENVIRONMENT, 'sandbox');
  assert.equal(sent.BUILD_FOLDER_CLI, 'dev1');
  assert.equal(sent.JOB_NAME_CLI, 'ipa-dev1-sandbox');
  assert.ok(!('BUILD_OS' in sent));
});


for (const os of ['android', 'ios']) {
  test(`cdn splits <folder>/${os} into BUILD_FOLDER_CLI and BUILD_OS`, () => {
    const { variables, folder, os: sentOs } = buildPipelineVariables(
      { buildType: 'cdn-dev', buildTarget: `release/${os}` },
      {}
    );
    assert.deepEqual(asObject(variables), {
      TRIGGER_SOURCE: 'cli',
      BUILD_TYPE: 'cdn',
      ENVIRONMENT: 'dev',
      BUILD_FOLDER_CLI: 'release',
      JOB_NAME_CLI: `cdn-release-${os}-dev`,
      ENABLE_RELEASE_LOG: 'false',
      BUILD_OS: os
    });
    assert.equal(folder, 'release');
    assert.equal(sentOs, os);
  });
}


test('cdn without an OS fails locally before any API call', () => {
  assert.throws(
    () => buildPipelineVariables({ buildType: 'cdn-live', buildTarget: 'release' }, {}),
    /<folder>\/android hoặc <folder>\/ios/
  );
  assert.throws(
    () => buildPipelineVariables({ buildType: 'cdn-live', buildTarget: 'release/windows' }, {}),
    /<folder>\/android hoặc <folder>\/ios/
  );
});


test('a non-cdn target with an OS is rejected', () => {
  assert.throws(
    () => buildPipelineVariables({ buildType: 'apk-dev', buildTarget: 'release/android' }, {}),
    /không kèm OS/
  );
});


test('unknown build types and environments are rejected', () => {
  for (const buildType of ['apkpad-live', 'web-live', 'apk-qc', 'apk', 'cdn-live-extra', '']) {
    assert.throws(() => parseBuildConfig(buildType, 'release'), /Build type không hợp lệ/);
  }
});


test('ENABLE_RELEASE_LOG is sent as true for truthy .env values', () => {
  for (const value of ['1', 'true', 'YES', ' on ']) {
    const { variables } = buildPipelineVariables(
      { buildType: 'apk-live', buildTarget: 'release' },
      { ENABLE_RELEASE_LOG: value }
    );
    assert.equal(asObject(variables).ENABLE_RELEASE_LOG, 'true');
  }
});


test('no build type sends Telegram override variables (CI uses the project TELEGRAM_CHAT_ID)', () => {
  const environment = {
    TELEGRAM_CHAT_ID: '-100123',
    TELEGRAM_ID_CHAT_NOTI: '-100123',
    TELEGRAM_TOPIC_CHAT_NOTI: '42'
  };
  for (const [buildType, buildTarget] of [['apk-dev', 'dev1'], ['ipa-dev', 'dev1'], ['cdn-dev', 'dev1/ios']]) {
    const sent = asObject(buildPipelineVariables({ buildType, buildTarget }, environment).variables);
    for (const key of Object.keys(sent)) {
      assert.ok(!key.startsWith('TELEGRAM'), `${buildType} sent ${key}`);
    }
  }
});
