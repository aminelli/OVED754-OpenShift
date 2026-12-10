@echo off

echo "Avvio processo di creazione immagine Docker"

docker build -t ubuntu-rai-base:v2.0 .

echo " "
echo " "

docker images --filter "reference=ubuntu*"
pause

echo " "
echo " "

echo "Modifica tag immagine Docker"

docker tag ubuntu-rai-base:v2.0 aminelli/ubuntu-rai-base:v2.0

docker images --filter "reference=aminelli/*"
pause

echo "Avvio push su dockerhub"

docker push aminelli/ubuntu-rai-base:v2.0

echo " Fine operazione "


