# 离线地理数据库

`geography.sqlite3.zip` 是应用使用的只读 GeoNames 数据库压缩包，统一公开层级为：

`COUNTRY → ADMIN1 → ADMIN2 → ADMIN3 → LOCALITY`

ADM4 只在构建暂存库中用于解析归属，不随应用发布。运行时保留完整
COUNTRY–ADMIN3；LOCALITY 只保留 `PPLC`、`PPLA`、人口不少于 10 万的
`PPLA2`，以及人口不少于 50 万且具有有效行政父级的主要 `PPL`。
`PPLA3–PPLA5`、其余普通 `PPL`、缺失有效行政父级的记录不会发布，行政县、
郡、区也不会作为 City 混入。

应用首次运行时根据 `geography.manifest.json` 校验数据库的 SHA-256，并将其
解压到版本化的本地应用数据目录。数据库的生成、更新与校验工具仅供维护者
本地使用，不包含在公开仓库中。

名称只保留九种界面语言中每种语言的最佳名称，完全相同的重复翻译不会重复
存储；同时为每个地点保留一个当地语言回退名称。

反向定位的空间索引同时包含公开 LOCALITY 和已折叠到行政实体的城市驻地，
避免深圳、厦门、上海等驻地因展示去重而从空间查询中消失。默认只接受
25 km 内的候选；超出可信距离时返回原始经纬度，不强行匹配远方城市。

## 来源与许可

数据来自 [GeoNames](https://www.geonames.org/)，按照
[Creative Commons Attribution 4.0](https://creativecommons.org/licenses/by/4.0/)
使用。GeoNames 数据按原样提供；本项目的报告只保证导入与结构完整性，不声称
现实世界数据绝对无误。
