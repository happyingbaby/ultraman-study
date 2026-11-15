# 媒体上传至 OSS 并长期保留

## 状态

已接受。家长明确要求“长期保留。图片视频录音可以上传至 oss”。此前 30 天自动删除只是建议，未被接受。

## 背景与决定

孩子使用录音、纸笔答案照片作答，家长需要回看并复核。图片、视频、录音文件上传至 OSS，采用长期保留策略，不按 30 天期限自动删除。

本决定包含视频存储，但不确定视频的具体用途、第一版录制或导入入口及 AI 视频评价范围。后续部署信息已确定使用阿里云 OSS 北京地域的 `fdeline-oss` Bucket，Endpoint 为 `oss-cn-beijing.aliyuncs.com`，项目对象前缀为 `ultraman/`，媒体访问入口为 `oss.fdeline.com/ultraman`。已按用户指定找到 `bible_library` 的现有上传授权与访问签名配置，具体位置见[部署检查](../deployment/environment-discovery.md)；本项目尚未接入或验证权限，未创建或上传任何云资源。

家长随后举出的英语朗读、判断读音是否标准，是已明确的媒体使用场景；这一场景可用录音实现，并未因此确定必须录视频，也不取消既定的视频存储范围。

## 后果与取舍

保留原文件可支持日后回看和复核，也使存储容量随使用增长；容量、访问流量费用与预算需要在配置时明确。长期保留不等同于备份或永久不丢失的承诺。主动删除、备份恢复、上传失败处理和媒体与学习记录的关联规则仍待确定。

## 实现建议（尚未作为访谈决策确认）

媒体采用私有存储，由服务端校验家庭和学习档案权限后提供短期访问授权；客户端不持有长期云访问密钥。具体实现待技术设计阶段确定。

阿里云官方文档提供了[私有资源访问方案](https://www.alibabacloud.com/help/en/oss/how-to-apply-the-private-permission-to-the-actual-business)和[移动端临时授权直传方案](https://www.alibabacloud.com/help/en/oss/user-guide/set-up-direct-data-transfer-for-mobile-apps)，作为具体实现的参考。Bucket 已由用户指定，不代表已验证账号权限或执行配置。
